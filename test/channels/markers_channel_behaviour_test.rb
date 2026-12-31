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
    assert_broadcasts(stream, 1) { marker.share_with(squad: true) }
    assert_broadcasts(stream, 1) { marker.update!(note: "empty by now") }
    assert_broadcasts(stream, 1) { marker.share_with }
    assert_no_broadcasts(stream) { marker.update!(note: "secret") }

    marker.share_with(squad: true)
    assert_broadcasts(stream, 1) { marker.destroy! }
  end

  test "leaving ends the sharing for good, and the squad hears of it" do
    mate = create(:user)
    squad = Squad.create!(@user)
    Squad.join(squad.code, mate)
    create(:marker, user: @user).share_with(squad: true)

    assert_no_broadcasts("markers:squad:#{squad.code}") { Squad.leave(mate) }
    Squad.join(squad.code, mate)
    assert_broadcasts("markers:squad:#{squad.code}", 1) { Squad.leave(@user) }
    Squad.join(squad.code, @user)

    assert_empty Marker.shared_with(mate)
  end

  test "follows the user's fleets, and friends hear of it on their own stream" do
    friend = create(:user)
    fleet = create(:fleet)
    membership = create(:fleet_membership, :accepted, fleet:, user: @user)
    friendship = create(:friendship, :accepted, requester: @user, addressee: friend)
    stub_connection(current_user: @user, oauth_token: nil)
    subscribe
    to_fleet, to_friend = "markers:fleet:#{fleet.id}", "markers:user:#{friend.id}"
    assert_has_stream to_fleet

    marker = create(:marker, user: @user)
    assert_broadcasts(to_fleet, 1) { marker.share_with(fleet_ids: [fleet.id]) }
    assert_broadcasts(to_fleet, 1) { marker.update!(note: "empty by now") }
    # Those who lose it are told as well.
    assert_broadcasts(to_fleet, 1) { assert_broadcasts(to_friend, 1) { marker.share_with(friends: true) } }
    assert_broadcasts(to_friend, 1) { marker.share_with(fleet_ids: [fleet.id]) }
    assert_no_broadcasts(to_friend) { marker.update!(note: "secret") }
    assert_broadcasts(to_fleet, 1) { membership.destroy! }
    assert_no_broadcasts(to_fleet) { marker.reload.update!(note: "secret") }
    assert_broadcasts(to_friend, 1) { friendship.destroy! }
  end

  test "removing a marker is told to the fleets it was shared with" do
    fleet = create(:fleet)
    create(:fleet_membership, :accepted, fleet:, user: @user)
    marker = create(:marker, user: @user)
    marker.share_with(fleet_ids: [fleet.id])

    assert_broadcasts("markers:fleet:#{fleet.id}", 1) { Marker.find(marker.id).destroy! }
  end
end
