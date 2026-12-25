# frozen_string_literal: true

require "openapi_helper"

class Api::V1::VehicleLoadoutsActivateTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/vehicles/{vehicle_id}/loadouts/{id}/activate" do
    parameter name: "vehicle_id", in: :path, description: "Vehicle id or serial", schema: {type: :string}
    parameter name: "id", in: :path, description: "Loadout id", schema: {type: :string, format: :uuid}

    put("Activate Vehicle Loadout") do
      operationId "activateVehicleLoadout"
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

  test "PUT /vehicles/:vehicle_id/loadouts/:id/activate activates the loadout" do
    loadout = create(:vehicle_loadout, vehicle: @vehicle)
    sign_in @user

    assert_api_response :put, 200, path_params: {vehicle_id: @vehicle.id, id: loadout.id}, body: {} do
      assert_equal true, parsed_body["active"]
    end
  end

  test "PUT /vehicles/:vehicle_id/loadouts/:id/activate replaces the loadout the ship flew" do
    loadout = create(:vehicle_loadout, vehicle: @vehicle)
    other = create(:vehicle_loadout, :active, vehicle: @vehicle, name: "Other")
    sign_in @user

    assert_api_response :put, 200, path_params: {vehicle_id: @vehicle.id, id: loadout.id}, body: {}

    assert_equal loadout, @vehicle.reload.active_loadout
    assert_empty other.reload.flying_vehicles
  end

  test "PUT /vehicles/:vehicle_id/loadouts/:id/activate leaves another ship of the model flying its own" do
    loadout = create(:vehicle_loadout, vehicle: @vehicle)
    sibling = create(:vehicle, user: @user, model: @vehicle.model)
    other = create(:vehicle_loadout, :active, vehicle: sibling, name: "Other")
    sign_in @user

    assert_api_response :put, 200, path_params: {vehicle_id: @vehicle.id, id: loadout.id}, body: {}

    assert_equal other, sibling.reload.active_loadout
  end

  test "PUT /vehicles/:vehicle_id/loadouts/:id/activate returns 404 for a loadout of another model" do
    loadout = create(:vehicle_loadout, user: @user)
    sign_in @user

    assert_api_response :put, 404, path_params: {vehicle_id: @vehicle.id, id: loadout.id}, body: {}
  end

  test "PUT /vehicles/:vehicle_id/loadouts/:id/activate returns 404 for missing loadout" do
    sign_in @user

    assert_api_response :put, 404, path_params: {vehicle_id: @vehicle.id, id: SecureRandom.uuid}, body: {}
  end

  test "PUT /vehicles/:vehicle_id/loadouts/:id/activate returns 401 when not signed in" do
    loadout = create(:vehicle_loadout, vehicle: @vehicle)

    assert_api_response :put, 401, path_params: {vehicle_id: @vehicle.id, id: loadout.id}, body: {}
  end

  test "PUT /vehicles/:vehicle_id/loadouts/:id/activate with OAuth bearer token" do
    loadout = create(:vehicle_loadout, vehicle: @vehicle)

    assert_api_response :put, 200,
      path_params: {vehicle_id: @vehicle.id, id: loadout.id},
      headers: oauth_headers_for(@user, scopes: ["hangar", "hangar:write"]),
      body: {}
  end

  test "PUT /vehicles/:vehicle_id/loadouts/:id/activate flies a system loadout as it is" do
    loadout = create(:vehicle_loadout, :system, model: @vehicle.model)
    sign_in @user

    assert_no_difference -> { VehicleLoadout.count } do
      assert_api_response :put, 200, path_params: {vehicle_id: @vehicle.id, id: loadout.id}, body: {} do
        assert_equal [true, true], parsed_body.values_at("active", "system")
      end
    end
    assert_equal loadout, @vehicle.reload.active_loadout
  end

  test "PUT /vehicles/:vehicle_id/loadouts/:id/activate returns 404 for a system loadout the game dropped" do
    loadout = create(:vehicle_loadout, :system, model: @vehicle.model, sc_version: nil)
    sign_in @user

    assert_api_response :put, 404, path_params: {vehicle_id: @vehicle.id, id: loadout.id}, body: {}
  end
end
