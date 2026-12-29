# frozen_string_literal: true

require "test_helper"

# Named for the behaviour rather than the channel: the asyncapi suite owns
# `BeaconsChannelTest`.
class BeaconsChannelBehaviourTest < ActionCable::Channel::TestCase
  tests BeaconsChannel

  setup do
    Squad.reset!
    @user = create(:user)
    @fleet = create(:fleet)
    create(:fleet_membership, :accepted, fleet: @fleet, user: @user)
  end

  teardown { Squad.reset! }

  def token(scopes)
    create(:oauth_access_token, resource_owner_id: @user.id, scopes:)
  end

  test "follows the user's fleets and squad" do
    other = create(:fleet)
    create(:fleet_membership, :invited, fleet: other, user: @user)
    squad = Squad.create!(@user)
    stub_connection(current_user: @user, oauth_token: token("game:beacons"))

    subscribe

    assert subscription.confirmed?
    assert_has_stream "beacons:user:#{@user.id}"
    assert_has_stream "beacons:fleet:#{@fleet.id}"
    assert_has_stream "beacons:squad:#{squad.code}"
    assert_has_no_stream "beacons:fleet:#{other.id}"
  end

  test "a token without game:beacons is refused" do
    stub_connection(current_user: @user, oauth_token: token("game:live fleet"))

    subscribe

    assert subscription.rejected?
  end

  test "notices a squad joined and a fleet left, and says so once" do
    stub_connection(current_user: @user, oauth_token: nil)
    subscribe
    squad = Squad.create!(@user)
    @user.fleet_memberships.sole.update_columns(discarded_at: Time.current)

    2.times { subscription.send(:check) }

    assert_has_stream "beacons:squad:#{squad.code}"
    assert_has_no_stream "beacons:fleet:#{@fleet.id}"
    assert_equal [{"type" => "changed", "id" => nil}], transmissions
  end

  test "a beacon reaches its fleets and says nothing about itself" do
    beacon = nil
    assert_broadcasts("beacons:fleet:#{@fleet.id}", 1) { beacon = create(:beacon, to: [@fleet], note: "secret") }

    assert_equal({"type" => "changed", "id" => beacon.id}, JSON.parse(broadcasts("beacons:fleet:#{@fleet.id}").last))
  end

  test "whoever saw a beacon hears when its caller leaves the fleet or squad, or deletes the account" do
    caller = create(:user)
    membership = create(:fleet_membership, :accepted, fleet: @fleet, user: caller)
    squad = Squad.create!(caller)
    create(:beacon, user: caller, to: [@fleet], squad_code: squad.code)

    assert_broadcasts("beacons:squad:#{squad.code}", 1) { Squad.leave(caller) }
    assert_broadcasts("beacons:fleet:#{@fleet.id}", 1) { membership.discard }
    assert_not_empty capture_broadcasts("beacons:fleet:#{@fleet.id}") { caller.destroy! }
  end

  test "a helper who leaves the fleet is no longer on the way, nor is anybody once the caller leaves" do
    caller = create(:user)
    membership = create(:fleet_membership, :accepted, fleet: @fleet, user: caller)
    beacon = create(:beacon, user: caller, to: [@fleet], helpers_wanted: 2)
    other = create(:user)
    create(:fleet_membership, :accepted, fleet: @fleet, user: other)
    [@user, other].each { |helper| assert_nil beacon.respond(helper) }

    assert_not_empty capture_broadcasts("beacons:user:#{caller.id}") { @user.fleet_memberships.sole.discard }
    assert_equal [other.id], beacon.reload.helpers.map(&:user_id)

    membership.discard
    assert_empty beacon.reload.helpers
  end

  test "friends hear of a beacon sent to them, and both hear when they become or stop being friends" do
    friend = create(:user)
    friendship = create(:friendship, requester: @user, addressee: friend)
    stream = "beacons:user:#{friend.id}"

    assert_broadcasts(stream, 1) { friendship.accept! }
    assert_broadcasts(stream, 1) { create(:beacon, user: @user, friends: true) }
    assert_not_empty capture_broadcasts("beacons:user:#{@user.id}") { friendship.destroy! }
    assert_equal({"type" => "changed", "id" => nil}, JSON.parse(broadcasts(stream).last))
  end

  test "a friend request that isn't accepted is nobody's news" do
    friend = create(:user)

    assert_no_broadcasts("beacons:user:#{@user.id}") do
      create(:friendship, requester: @user, addressee: friend).decline!
    end
  end

  test "the caller hears when a helper deletes their account" do
    beacon = create(:beacon, user: @user, to: [@fleet])
    helper = create(:user)
    beacon.respond(helper)

    assert_broadcasts("beacons:user:#{@user.id}", 1) { helper.destroy! }
  end
end
