# frozen_string_literal: true

require "test_helper"

# Named for the behaviour rather than the channel: the asyncapi suite owns
# `MarkersChannelTest`.
class MarkersChannelBehaviourTest < ActionCable::Channel::TestCase
  tests MarkersChannel

  setup do
    Squad.reset!
    @user = create(:user)
  end

  teardown { Squad.reset! }

  def token(scopes)
    create(:oauth_access_token, resource_owner_id: @user.id, scopes:)
  end

  test "follows the user and their squad" do
    squad = Squad.create!(@user)
    stub_connection(current_user: @user, oauth_token: token("game:markers"))

    subscribe

    assert subscription.confirmed?
    assert_has_stream "markers:user:#{@user.id}"
    assert_has_stream "markers:squad:#{squad.code}"
  end

  test "a token without game:markers is refused" do
    stub_connection(current_user: @user, oauth_token: token("game:live game:beacons"))

    subscribe

    assert subscription.rejected?
  end

  test "notices a squad joined and left, and says so once each" do
    stub_connection(current_user: @user, oauth_token: nil)
    subscribe
    squad = Squad.create!(@user)

    2.times { subscription.send(:check) }
    assert_has_stream "markers:squad:#{squad.code}"
    assert_equal 1, transmissions.size

    Squad.leave(@user)
    2.times { subscription.send(:check) }
    assert_has_no_stream "markers:squad:#{squad.code}"
    assert_equal 2, transmissions.size
  end

  test "the squad only hears of markers shared with it, until they aren't any more" do
    squad = Squad.create!(@user)
    stream = "markers:squad:#{squad.code}"
    marker = nil

    assert_no_broadcasts(stream) { marker = create(:marker, user: @user) }
    assert_broadcasts(stream, 1) { marker.share }
    assert_broadcasts(stream, 1) { marker.update!(note: "empty by now") }
    assert_broadcasts(stream, 1) { marker.unshare }
    assert_no_broadcasts(stream) { marker.update!(note: "secret") }

    marker.share
    assert_broadcasts(stream, 1) { marker.destroy! }
  end

  test "leaving ends the sharing for good, and the squad hears of it" do
    mate = create(:user)
    squad = Squad.create!(@user)
    Squad.join(squad.code, mate)
    create(:marker, user: @user).share

    assert_no_broadcasts("markers:squad:#{squad.code}") { Squad.leave(mate) }
    Squad.join(squad.code, mate)
    assert_broadcasts("markers:squad:#{squad.code}", 1) { Squad.leave(@user) }
    Squad.join(squad.code, @user)

    assert_empty Marker.shared_with(mate)
  end
end
