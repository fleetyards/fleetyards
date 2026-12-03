# frozen_string_literal: true

require "test_helper"

class Api::V1::FleetEventSlotsRequiredAwardsTest < ActionDispatch::IntegrationTest
  setup do
    Flipper.enable("fleet_mission_builder")
    Flipper.enable("fleet_awards")
    @admin = create(:user)
    @member = create(:user)
    @fleet = create(:fleet, admins: [@admin], members: [@member])
    @event = create(:fleet_event, :open, fleet: @fleet, created_by: @admin)
    @slot = create(:fleet_event_slot, slottable: create(:fleet_event_team, fleet_event: @event))
    @helmsman = create(:fleet_award, fleet: @fleet, name: "Capital Ship Helmsman")
  end

  teardown do
    Flipper.disable("fleet_mission_builder")
    Flipper.disable("fleet_awards")
  end

  test "an officer sets the awards a slot requires" do
    sign_in @admin

    put "/api/v1/fleet-event-slots/#{@slot.id}", params: {requiredAwardIds: [@helmsman.id]}, as: :json

    assert_response :ok
    assert_equal [@helmsman.id], response.parsed_body["requiredAwardIds"]
  end

  test "a fleet without the feature cannot set slot requirements" do
    Flipper.disable("fleet_awards")
    sign_in @admin

    put "/api/v1/fleet-event-slots/#{@slot.id}", params: {requiredAwardIds: [@helmsman.id]}, as: :json

    assert_response :ok
    assert_empty @slot.reload.required_award_ids
  end

  test "a member without the award is told what the slot needs" do
    @slot.update!(required_award_ids: [@helmsman.id])

    sign_in @member
    post "/api/v1/fleet-event-slots/#{@slot.id}/signup", params: {status: "confirmed"}, as: :json

    assert_response :bad_request
    assert_includes response.body, "Capital Ship Helmsman"
  end

  test "an officer can place the member anyway" do
    @slot.update!(required_award_ids: [@helmsman.id])
    signup = create(:fleet_event_signup, fleet_event: @event, fleet_event_slot: nil,
      fleet_membership: @fleet.fleet_memberships.find_by!(user: @member), status: "interested")

    sign_in @admin
    patch "/api/v1/fleet-event-signups/#{signup.id}/assign", params: {fleetEventSlotId: @slot.id}, as: :json

    assert_response :ok
    assert_equal @slot.id, signup.reload.fleet_event_slot_id
  end
end
