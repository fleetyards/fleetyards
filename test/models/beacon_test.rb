# frozen_string_literal: true

require "test_helper"

class BeaconTest < ActiveSupport::TestCase
  setup do
    Squad.reset!
    @fleet = create(:fleet)
  end

  teardown { Squad.reset! }

  test "goes with the user, and so do their answers" do
    beacon = create(:beacon, to: [@fleet])
    helper = create(:user)
    beacon.respond(helper)

    helper.destroy!
    assert_empty BeaconResponse.all

    beacon.user.destroy!
    assert_not Beacon.exists?(beacon.id)
    assert_empty BeaconFleet.all
  end

  test "a friendship is saved even if nobody can be told" do
    friendship = create(:friendship)
    create(:beacon, user: friendship.requester, to: [@fleet])

    ActionCable.server.stubs(:broadcast).raises(Redis::TimeoutError)
    Appsignal.expects(:report_error).at_least_once

    friendship.accept!
    assert friendship.reload.accepted?
  end

  test "a helper who stops being a friend makes room even if nobody can be told" do
    friendship = create(:friendship, :accepted)
    beacon = create(:beacon, user: friendship.requester, friends: true)
    beacon.respond(friendship.addressee)
    ActionCable.server.stubs(:broadcast).raises(Redis::TimeoutError)
    Appsignal.stubs(:report_error)

    friendship.destroy!

    assert_empty beacon.reload.helpers
  end

  test "tells of a beacon whose helper has left a fleet but still comes" do
    helper = create(:user)
    membership = create(:fleet_membership, :accepted, fleet: create(:fleet), user: helper)
    create(:fleet_membership, :accepted, fleet: @fleet, user: helper)
    caller = create(:fleet_membership, :accepted, fleet: @fleet, user: create(:user)).user
    beacon = create(:beacon, user: caller, to: [@fleet])
    beacon.respond(helper)

    BeaconsChannel.expects(:announce).with(beacon).at_least_once
    membership.destroy!

    assert beacon.reload.helper?(helper)
  end

  test "sends away a helper who has just stepped back" do
    beacon = create(:beacon, to: [@fleet])
    helper = create(:user)
    beacon.respond(helper)
    beacon.withdraw(helper)

    assert beacon.decline(helper)
    assert_equal :declined, beacon.respond(helper)
    assert_not beacon.decline(create(:user))
  end

  test "does not take helpers once it is over" do
    beacon = create(:beacon, to: [@fleet])
    assert beacon.close("cancelled")

    assert_equal :closed, beacon.respond(create(:user))
    assert beacon.close("done"), "it is over, as asked"
    assert_equal "cancelled", beacon.reload.outcome
  end

  test "the cleanup removes what is over for a day, and keeps the rest" do
    old = create(:beacon, to: [@fleet], expires_at: 25.hours.ago)
    old.responses.create!(user: create(:user))
    kept = [create(:beacon, to: [@fleet], expires_at: 23.hours.ago), create(:beacon, to: [@fleet])]

    Cleanup::BeaconsJob.new.perform

    assert_equal kept.map(&:id).sort, Beacon.pluck(:id).sort
    assert_empty BeaconResponse.all
  end

  test "a position keeps only its own fields, and is nothing without them" do
    good = {"system" => "nyx", "body" => "Nyx1", "at" => "2026-12-29T10:00:00.950Z", "gameTime" => 32_244_422_057_991, "pos" => [1, 2.5, -3]}

    assert_equal good.merge("pos" => [1.0, 2.5, -3.0]), BeaconPosition.sanitize(good.merge("secret" => 1))
    assert_nil BeaconPosition.sanitize(good.merge("body" => "no spaces"))["body"]
    [-1, 2**53, "1"].each { |time| assert_nil BeaconPosition.sanitize(good.merge("gameTime" => time))["gameTime"] }
    [nil, "x", good.merge("system" => "sol"), good.merge("at" => "now"), good.merge("pos" => [1, 2]), good.merge("pos" => [1, 2, 1e14]),
      good.merge("pos" => [1, 2, "3"])].each { |raw| assert_nil BeaconPosition.sanitize(raw), raw.inspect }
  end
end
