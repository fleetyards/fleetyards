# frozen_string_literal: true

require "openapi_helper"

class Api::V1::LoadoutsSlotsTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/loadouts/{id}/slots" do
    parameter name: "id", in: :path, description: "Loadout id", schema: {type: :string, format: :uuid}

    get("Loadout Slots") do
      operationId "loadoutSlots"
      tags "Loadouts"
      produces "application/json"

      security [
        {SessionCookie: []},
        {Oauth2: ["hangar", "hangar:read"]},
        {OpenId: ["hangar", "hangar:read"]}
      ]

      response(200, "successful") do
        schema ::V1::Schemas::Loadouts::LoadoutSlotList
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    @user = create(:user)
    @loadout = create(:vehicle_loadout, :fleetyards, user: @user)
  end

  test "GET /loadouts/:id/slots reads the player's loadout" do
    sign_in @user

    assert_api_response :get, 200, path_params: {id: @loadout.id}
  end

  test "GET /loadouts/:id/slots returns 404 for another player's loadout" do
    sign_in create(:user)

    assert_api_response :get, 404, path_params: {id: @loadout.id}
  end

  test "GET /loadouts/:id/slots returns 401 when not signed in" do
    assert_api_response :get, 401, path_params: {id: @loadout.id}
  end
end
