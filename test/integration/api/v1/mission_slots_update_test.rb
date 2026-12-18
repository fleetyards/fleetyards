# frozen_string_literal: true

require "openapi_helper"

class Api::V1::MissionSlotsUpdateTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/mission-slots/{id}" do
    parameter name: "id", in: :path, schema: {type: :string}

    put("Update Mission Slot") do
      operationId "updateMissionSlot"
      tags "Missions"
      consumes "application/json"
      produces "application/json"

      request_body required: true, schema: ::V1::Schemas::Inputs::MissionSlotUpdateInput

      security [
        {SessionCookie: []},
        {Oauth2: ["fleet", "fleet:write"]},
        {OpenId: ["fleet", "fleet:write"]}
      ]

      response(200, "successful") do
        schema ::V1::Schemas::Fleets::Missions::MissionSlot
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
    @fleet = create(:fleet, admins: [@admin])
    @mission = create(:mission, fleet: @fleet, created_by: @admin)
    @team = create(:mission_team, mission: @mission)
    @slot = create(:mission_slot, slottable: @team)
  end

  test "PUT /mission-slots/:id updates the slot" do
    sign_in @admin

    assert_api_response :put, 200, path_params: {id: @slot.id}, body: {title: "Co-Pilot"} do
      assert_equal "Co-Pilot", parsed_body["title"]
    end
  end

  test "PUT /mission-slots/:id with OAuth bearer token" do
    assert_api_response :put, 200,
      path_params: {id: @slot.id},
      headers: oauth_headers_for(@admin, scopes: ["fleet", "fleet:write"]),
      body: {title: "Co-Pilot"}
  end

  test "PUT /mission-slots/:id returns 403 for OAuth token with wrong scope" do
    assert_api_response :put, 403,
      path_params: {id: @slot.id},
      headers: oauth_headers_for(@admin, scopes: ["public"]),
      body: {title: "Co-Pilot"}
  end

  test "PUT /mission-slots/:id returns 401 when not signed in" do
    assert_api_response :put, 401,
      path_params: {id: @slot.id},
      body: {title: "Co-Pilot"}
  end

  test "PATCH /mission-slots/:id refuses an officer removed from the fleet" do
    officer = create(:user)
    membership = create(:fleet_membership, fleet: @fleet, user: officer, fleet_role: @fleet.fleet_roles.ranked.second, aasm_state: :accepted)
    membership.discard
    sign_in officer

    patch "/api/v1/mission-slots/#{@slot.id}", params: {title: "changed"}, as: :json

    assert_response :forbidden
    assert_not_equal "changed", @slot.reload.title
  end
end
