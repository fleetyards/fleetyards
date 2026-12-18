# frozen_string_literal: true

require "openapi_helper"

class Api::V1::FleetEventSignupsAssignTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/fleet-event-signups/{id}/assign" do
    parameter name: "id", in: :path, schema: {type: :string}

    patch("Admin: assign or update a signup") do
      operationId "assignFleetEventSignup"
      tags "Fleet Event Signups"
      consumes "application/json"
      produces "application/json"

      request_body schema: ::V1::Schemas::Inputs::FleetEventSignupAssignInput, required: true

      security [
        {SessionCookie: []},
        {Oauth2: ["fleet", "fleet:write"]},
        {OpenId: ["fleet", "fleet:write"]}
      ]

      response(200, "successful - the signup now in the slot; a member's seat of the other kind stays, so this may be their other signup") do
        schema ::V1::Schemas::Fleets::Events::FleetEventSignup
      end

      response(400, "bad request") do
        schema ::Shared::V1::Schemas::ValidationError
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    Flipper.enable("fleet_mission_builder")
    @admin = create(:user)
    @member = create(:user)
    @fleet = create(:fleet, admins: [@admin], members: [@member])
    @fleet_event = create(:fleet_event, :open, fleet: @fleet, created_by: @admin)
    @fleet_event_team = create(:fleet_event_team, fleet_event: @fleet_event)
    @fleet_event_slot = create(:fleet_event_slot, slottable: @fleet_event_team)
    @other_slot = create(:fleet_event_slot, slottable: @fleet_event_team)

    membership = @fleet.fleet_memberships.find_by(user: @member)
    @signup = create(:fleet_event_signup,
      fleet_event: @fleet_event,
      fleet_event_slot: nil,
      fleet_membership: membership,
      status: "interested")
  end

  test "PATCH /fleet-event-signups/:id/assign assigns slot and status" do
    sign_in @admin

    assert_api_response :patch, 200,
      path_params: {id: @signup.id},
      body: {fleetEventSlotId: @other_slot.id, status: "confirmed"} do
      assert_equal "confirmed", parsed_body["status"]
      assert_equal @other_slot.id, parsed_body["fleetEventSlotId"]
    end
  end

  test "PATCH /fleet-event-signups/:id/assign with OAuth bearer token" do
    assert_api_response :patch, 200,
      path_params: {id: @signup.id},
      headers: oauth_headers_for(@admin, scopes: ["fleet", "fleet:write"]),
      body: {fleetEventSlotId: @other_slot.id, status: "confirmed"}
  end

  test "PATCH /fleet-event-signups/:id/assign returns 403 for OAuth token with wrong scope" do
    assert_api_response :patch, 403,
      path_params: {id: @signup.id},
      headers: oauth_headers_for(@admin, scopes: ["public"]),
      body: {fleetEventSlotId: @other_slot.id, status: "confirmed"}
  end

  test "PATCH /fleet-event-signups/:id/assign returns 401 when not signed in" do
    assert_api_response :patch, 401,
      path_params: {id: @signup.id},
      body: {fleetEventSlotId: @other_slot.id, status: "confirmed"}
  end

  test "PATCH /fleet-event-signups/:id/assign rejects a slot another member holds" do
    sign_in @admin
    create(:fleet_event_signup, fleet_event: @fleet_event, fleet_event_slot: @other_slot, status: "confirmed",
      fleet_membership: create(:fleet_membership, fleet: @fleet))

    assert_api_response :patch, 400,
      path_params: {id: @signup.id},
      body: {fleetEventSlotId: @other_slot.id, status: "confirmed"} do
      error = parsed_body["errors"].find { |field| field["attribute"] == "fleetEventSlotId" }
      assert_equal ["already_taken"], error["messages"].pluck("code")
    end
  end

  test "PATCH /fleet-event-signups/:id/assign answers a claim lost to a concurrent one with a 400" do
    sign_in @admin
    FleetEventSignup.any_instance.stubs(:valid?).returns(true)
    create(:fleet_event_signup, fleet_event: @fleet_event, fleet_event_slot: @other_slot, status: "confirmed",
      fleet_membership: create(:fleet_membership, fleet: @fleet))

    assert_api_response :patch, 400,
      path_params: {id: @signup.id},
      body: {fleetEventSlotId: @other_slot.id, status: "confirmed"} do
      error = parsed_body["errors"].find { |field| field["attribute"] == "fleetEventSlotId" }
      assert_equal ["already_taken"], error["messages"].pluck("code")
    end
  end

  test "PATCH /fleet-event-signups/:id/assign rejects a slot that was deleted" do
    sign_in @admin
    deleted_slot_id = @other_slot.id
    @other_slot.destroy!

    assert_api_response :patch, 400,
      path_params: {id: @signup.id},
      body: {fleetEventSlotId: deleted_slot_id, status: "confirmed"} do
      error = parsed_body["errors"].find { |field| field["attribute"] == "fleetEventSlotId" }
      assert_equal ["required"], error["messages"].pluck("code")
    end

    assert_nil @signup.reload.fleet_event_slot_id
  end

  test "PATCH /fleet-event-signups/:id/assign keeps the lead seat when the lead is given a ship seat" do
    sign_in @admin
    ship_slot = create(:fleet_event_slot, slottable: create(:fleet_event_ship, fleet_event_team: @fleet_event_team))
    @signup.update!(fleet_event_slot: @fleet_event_slot, status: "confirmed")

    assert_api_response :patch, 200,
      path_params: {id: @signup.id},
      body: {fleetEventSlotId: ship_slot.id, status: "confirmed"} do
      assert_equal ship_slot.id, parsed_body["fleetEventSlotId"]
      refute_equal @signup.id, parsed_body["id"]
    end

    assert_equal @fleet_event_slot.id, @signup.reload.fleet_event_slot_id
    assert @signup.team_seat
  end

  test "PATCH /fleet-event-signups/:id/assign moves the member's pool signup into the ship seat a lead is given" do
    sign_in @admin
    ship_slot = create(:fleet_event_slot, slottable: create(:fleet_event_ship, fleet_event_team: @fleet_event_team))
    lead = create(:fleet_event_signup, fleet_event: @fleet_event, fleet_event_slot: @fleet_event_slot,
      fleet_membership: @signup.fleet_membership, status: "confirmed")

    assert_api_response :patch, 200,
      path_params: {id: lead.id},
      body: {fleetEventSlotId: ship_slot.id, status: "confirmed"} do
      assert_equal @signup.id, parsed_body["id"]
    end

    assert_equal ship_slot.id, @signup.reload.fleet_event_slot_id
    assert_equal @fleet_event_slot.id, lead.reload.fleet_event_slot_id
  end

  test "PATCH /fleet-event-signups/:id/assign keeps the ship seat when its pilot is given the lead seat" do
    sign_in @admin
    ship_slot = create(:fleet_event_slot, slottable: create(:fleet_event_ship, fleet_event_team: @fleet_event_team))
    @signup.update!(fleet_event_slot: ship_slot, status: "confirmed")

    assert_api_response :patch, 200,
      path_params: {id: @signup.id},
      body: {fleetEventSlotId: @fleet_event_slot.id, status: "confirmed"} do
      assert_equal @fleet_event_slot.id, parsed_body["fleetEventSlotId"]
    end

    assert_equal ship_slot.id, @signup.reload.fleet_event_slot_id
  end

  test "PATCH /fleet-event-signups/:id/assign takes a lead off the lead seat and leaves their ship seat" do
    sign_in @admin
    ship_slot = create(:fleet_event_slot, slottable: create(:fleet_event_ship, fleet_event_team: @fleet_event_team))
    @signup.update!(fleet_event_slot: ship_slot, status: "confirmed")
    lead = create(:fleet_event_signup, fleet_event: @fleet_event, fleet_event_slot: @fleet_event_slot,
      fleet_membership: @signup.fleet_membership, status: "confirmed")

    assert_api_response :patch, 200, path_params: {id: lead.id}, body: {fleetEventSlotId: nil} do
      assert_equal "withdrawn", parsed_body["status"]
    end

    assert_equal ship_slot.id, @signup.reload.fleet_event_slot_id
    assert_equal "confirmed", @signup.status
  end
end
