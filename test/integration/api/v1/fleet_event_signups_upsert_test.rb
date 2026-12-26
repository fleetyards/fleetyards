# frozen_string_literal: true

require "openapi_helper"

class Api::V1::FleetEventSignupsUpsertTest < ActionDispatch::IntegrationTest
  setup do
    Flipper.enable("fleet_mission_builder")
    @admin = create(:user)
    @member = create(:user)
    @fleet = create(:fleet, admins: [@admin], members: [@member])
    @event = create(:fleet_event, :open, fleet: @fleet, created_by: @admin)
    @team = create(:fleet_event_team, fleet_event: @event)
    @slot = create(:fleet_event_slot, slottable: @team)
    sign_in @member
  end

  test "POST /fleets/:fleet/events/:slug/signup creates an interested signup by default" do
    post "/api/v1/fleets/#{@fleet.slug}/events/#{@event.slug}/signup", params: {}, as: :json

    assert_equal 201, response.status
    assert_equal "interested", JSON.parse(response.body)["status"]
  end

  test "POST /fleets/:fleet/events/:slug/signup finds the event when a deleted fleet had the same slug" do
    deleted = create(:fleet, fid: "RECLAIMED", admins: [create(:user)])
    deleted.update_columns(discarded_at: 1.month.ago)
    fleet = create(:fleet, fid: "RECLAIMED", admins: [@admin], members: [@member])
    event = create(:fleet_event, :open, fleet:, created_by: @admin)
    # Rewritten last, the live row sits behind the deleted one, as it does on live.
    fleet.touch

    post "/api/v1/fleets/#{fleet.slug}/events/#{event.slug}/signup", params: {}, as: :json

    assert_response :created
    assert_equal 1, event.fleet_event_signups.count
  end

  test "squadron visibility protects both event and slot signups" do
    squadron = create(:fleet_squadron, fleet: @fleet)
    @event.update!(visibility: "squadron", fleet_squadrons: [squadron])

    assert_no_difference -> { FleetEventSignup.count } do
      post "/api/v1/fleets/#{@fleet.slug}/events/#{@event.slug}/signup", params: {}, as: :json
      assert_response :forbidden

      post "/api/v1/fleet-event-slots/#{@slot.id}/signup", params: {status: "confirmed"}, as: :json
      assert_response :forbidden
    end

    create(:fleet_squadron_membership, fleet_squadron: squadron,
      fleet_membership: @fleet.fleet_memberships.find_by!(user: @member))

    post "/api/v1/fleets/#{@fleet.slug}/events/#{@event.slug}/signup", params: {}, as: :json
    assert_response :created
    post "/api/v1/fleet-event-slots/#{@slot.id}/signup", params: {status: "confirmed"}, as: :json
    assert_response :success
  end

  test "POST /fleets/:fleet/events/:slug/signup upserts existing event-level signup to a different status" do
    post "/api/v1/fleets/#{@fleet.slug}/events/#{@event.slug}/signup", params: {status: "interested"}, as: :json
    assert_equal 201, response.status

    post "/api/v1/fleets/#{@fleet.slug}/events/#{@event.slug}/signup", params: {status: "tentative"}, as: :json
    assert_equal 200, response.status
    assert_equal "tentative", JSON.parse(response.body)["status"]

    membership = @fleet.fleet_memberships.find_by(user: @member)
    assert_equal 1, @event.fleet_event_signups.where(fleet_membership: membership).where.not(status: "withdrawn").count
  end

  test "POST /fleets/:fleet/events/:slug/signup returns 409 when the member is already on a ship" do
    membership = @fleet.fleet_memberships.find_by(user: @member)
    ship_slot = create(:fleet_event_slot, slottable: create(:fleet_event_ship, fleet_event_team: @team))
    create(:fleet_event_signup, fleet_event: @event, fleet_event_slot: ship_slot, fleet_membership: membership, status: "confirmed")

    post "/api/v1/fleets/#{@fleet.slug}/events/#{@event.slug}/signup", params: {status: "interested"}, as: :json

    assert_equal 409, response.status
  end

  test "POST /fleets/:fleet/events/:slug/signup joins the pool beside a team seat" do
    membership = @fleet.fleet_memberships.find_by(user: @member)
    create(:fleet_event_signup, fleet_event: @event, fleet_event_slot: @slot, fleet_membership: membership, status: "confirmed")

    post "/api/v1/fleets/#{@fleet.slug}/events/#{@event.slug}/signup", params: {status: "interested"}, as: :json

    assert_equal 201, response.status
    assert_nil JSON.parse(response.body)["fleetEventSlotId"]
  end

  test "POST /fleet-event-slots/:id/signup takes a ship seat beside a team seat" do
    membership = @fleet.fleet_memberships.find_by(user: @member)
    create(:fleet_event_signup, fleet_event: @event, fleet_event_slot: @slot, fleet_membership: membership, status: "confirmed")
    ship_slot = create(:fleet_event_slot, slottable: create(:fleet_event_ship, fleet_event_team: @team))

    post "/api/v1/fleet-event-slots/#{ship_slot.id}/signup", params: {status: "confirmed"}, as: :json

    assert_equal 201, response.status
    assert_equal ship_slot.id, JSON.parse(response.body)["fleetEventSlotId"]
    assert_equal @slot.id, @slot.active_signups.sole.fleet_event_slot_id
  end

  test "POST /fleet-event-slots/:id/signup takes a team seat beside the pool" do
    post "/api/v1/fleets/#{@fleet.slug}/events/#{@event.slug}/signup", params: {status: "interested"}, as: :json
    pooled_id = JSON.parse(response.body)["id"]

    post "/api/v1/fleet-event-slots/#{@slot.id}/signup", params: {status: "confirmed"}, as: :json

    assert_equal 201, response.status
    assert_not_equal pooled_id, JSON.parse(response.body)["id"]
    assert_nil FleetEventSignup.find(pooled_id).fleet_event_slot_id
  end

  test "POST /fleet-event-slots/:id/signup takes a team seat beside a ship seat" do
    membership = @fleet.fleet_memberships.find_by(user: @member)
    ship_slot = create(:fleet_event_slot, slottable: create(:fleet_event_ship, fleet_event_team: @team))
    create(:fleet_event_signup, fleet_event: @event, fleet_event_slot: ship_slot, fleet_membership: membership, status: "confirmed")

    post "/api/v1/fleet-event-slots/#{@slot.id}/signup", params: {status: "confirmed"}, as: :json

    assert_equal 201, response.status
    assert_equal 1, ship_slot.active_signups.count
  end

  test "POST /fleet-event-slots/:id/signup promotes an existing event-level signup onto a ship seat" do
    ship_slot = create(:fleet_event_slot, slottable: create(:fleet_event_ship, fleet_event_team: @team))
    post "/api/v1/fleets/#{@fleet.slug}/events/#{@event.slug}/signup", params: {status: "interested"}, as: :json
    assert_equal 201, response.status

    post "/api/v1/fleet-event-slots/#{ship_slot.id}/signup", params: {status: "confirmed"}, as: :json
    assert_equal 200, response.status
    data = JSON.parse(response.body)
    assert_equal "confirmed", data["status"]
    assert_equal ship_slot.id, data["fleetEventSlotId"]

    membership = @fleet.fleet_memberships.find_by(user: @member)
    assert_equal 1, @event.fleet_event_signups.where(fleet_membership: membership).where.not(status: "withdrawn").count
  end

  test "POST /fleet-event-slots/:id/signup coerces tentative requests to confirmed when binding to a slot" do
    post "/api/v1/fleet-event-slots/#{@slot.id}/signup", params: {status: "tentative"}, as: :json

    assert_equal 201, response.status
    assert_equal "confirmed", JSON.parse(response.body)["status"]
  end

  test "POST /fleet-event-slots/:id/signup returns 409 when the member is already in a different slot" do
    other_slot = create(:fleet_event_slot, slottable: @team)
    membership = @fleet.fleet_memberships.find_by(user: @member)
    create(:fleet_event_signup, fleet_event: @event, fleet_event_slot: other_slot, fleet_membership: membership, status: "confirmed")

    post "/api/v1/fleet-event-slots/#{@slot.id}/signup", params: {status: "confirmed"}, as: :json

    assert_equal 409, response.status
  end

  test "POST /fleet-event-slots/:id/signup rejects signups when the event is past" do
    @event.update!(starts_at: 2.hours.ago, ends_at: 1.hour.ago)

    post "/api/v1/fleet-event-slots/#{@slot.id}/signup", params: {status: "confirmed"}, as: :json

    assert_includes [403, 400], response.status
  end

  test "PATCH /fleet-event-signups/:id/assign assigns an unassigned signup to a slot and promotes it to confirmed" do
    other_member = create(:user)
    other_membership = create(:fleet_membership, fleet: @fleet, user: other_member, aasm_state: "accepted")
    signup = create(:fleet_event_signup, fleet_event: @event, fleet_event_slot: nil, fleet_membership: other_membership, status: "interested")

    sign_out @member
    sign_in @admin

    patch "/api/v1/fleet-event-signups/#{signup.id}/assign",
      params: {fleetEventSlotId: @slot.id},
      as: :json

    assert_equal 200, response.status, "got #{response.status}: #{response.body}"
    data = JSON.parse(response.body)
    assert_equal @slot.id, data["fleetEventSlotId"]
    assert_equal "confirmed", data["status"]
  end
end
