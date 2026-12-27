# frozen_string_literal: true

require "openapi_helper"

class Api::V1::VehicleLoadoutsDestroyTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/vehicles/{vehicle_id}/loadouts/{id}" do
    parameter name: "vehicle_id", in: :path, description: "Vehicle id or serial", schema: {type: :string}
    parameter name: "id", in: :path, description: "Loadout id", schema: {type: :string, format: :uuid}

    delete("Delete Vehicle Loadout") do
      operationId "destroyVehicleLoadout"
      tags "VehicleLoadouts"
      consumes "application/json"
      produces "application/json"

      security [
        {SessionCookie: []},
        {Oauth2: ["hangar", "hangar:write"]},
        {OpenId: ["hangar", "hangar:write"]}
      ]

      response(200, "successful") do
        schema ::V1::Schemas::Vehicles::VehicleLoadout
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    @user = create(:user)
    @vehicle = create(:vehicle, user: @user, model: create(:model, production_status: "flight-ready"))
  end

  test "DELETE /vehicles/:vehicle_id/loadouts/:id deletes the loadout" do
    loadout = create(:vehicle_loadout, vehicle: @vehicle)
    sign_in @user

    assert_api_response :delete, 200, path_params: {vehicle_id: @vehicle.id, id: loadout.id}
  end

  test "DELETE /vehicles/:vehicle_id/loadouts/:id returns 404 for missing loadout" do
    sign_in @user

    assert_api_response :delete, 404, path_params: {vehicle_id: @vehicle.id, id: SecureRandom.uuid}
  end

  test "DELETE /vehicles/:vehicle_id/loadouts/:id returns 401 when not signed in" do
    loadout = create(:vehicle_loadout, vehicle: @vehicle)

    assert_api_response :delete, 401, path_params: {vehicle_id: @vehicle.id, id: loadout.id}
  end

  test "DELETE /vehicles/:vehicle_id/loadouts/:id with OAuth bearer token" do
    loadout = create(:vehicle_loadout, vehicle: @vehicle)

    assert_api_response :delete, 200,
      path_params: {vehicle_id: @vehicle.id, id: loadout.id},
      headers: oauth_headers_for(@user, scopes: ["hangar", "hangar:write"])
  end

  test "DELETE /vehicles/:vehicle_id/loadouts/:id returns 403 for a system loadout" do
    loadout = create(:vehicle_loadout, :system, model: @vehicle.model, name: "Wikelo Special")
    sign_in @user

    assert_api_response :delete, 403, path_params: {vehicle_id: @vehicle.id, id: loadout.id}
    assert_equal "Wikelo Special", loadout.reload.name
  end
end
