# frozen_string_literal: true

require "openapi_helper"

class Api::V1::VehicleLoadoutsDeactivateTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/vehicles/{vehicle_id}/loadouts/{id}/activate" do
    parameter name: "vehicle_id", in: :path, description: "Vehicle id or serial", schema: {type: :string}
    parameter name: "id", in: :path, description: "Loadout id", schema: {type: :string, format: :uuid}

    delete("Deactivate Vehicle Loadout") do
      operationId "deactivateVehicleLoadout"
      tags "VehicleLoadouts"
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

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    @user = create(:user)
    @vehicle = create(:vehicle, user: @user, model: create(:model, production_status: "flight-ready"))
  end

  test "DELETE /vehicles/:vehicle_id/loadouts/:id/activate puts the ship back to stock" do
    loadout = create(:vehicle_loadout, :system, model: @vehicle.model)
    @vehicle.update!(active_loadout: loadout)
    sign_in @user

    assert_api_response :delete, 200, path_params: {vehicle_id: @vehicle.id, id: loadout.id} do
      assert_equal false, parsed_body["active"]
    end
    assert_nil @vehicle.reload.active_loadout
  end

  test "DELETE /vehicles/:vehicle_id/loadouts/:id/activate keeps another loadout the ship flies" do
    flown = create(:vehicle_loadout, :active, vehicle: @vehicle, name: "Flown")
    idle = create(:vehicle_loadout, vehicle: @vehicle, name: "Idle")
    sign_in @user

    assert_api_response :delete, 200, path_params: {vehicle_id: @vehicle.id, id: idle.id}
    assert_equal flown, @vehicle.reload.active_loadout
  end

  test "DELETE /vehicles/:vehicle_id/loadouts/:id/activate returns 404 for missing loadout" do
    sign_in @user

    assert_api_response :delete, 404, path_params: {vehicle_id: @vehicle.id, id: SecureRandom.uuid}
  end

  test "DELETE /vehicles/:vehicle_id/loadouts/:id/activate returns 401 when not signed in" do
    loadout = create(:vehicle_loadout, vehicle: @vehicle)

    assert_api_response :delete, 401, path_params: {vehicle_id: @vehicle.id, id: loadout.id}
  end
end
