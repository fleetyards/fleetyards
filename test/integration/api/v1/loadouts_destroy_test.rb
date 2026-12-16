# frozen_string_literal: true

require "openapi_helper"

class Api::V1::LoadoutsDestroyTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/loadouts/{id}" do
    parameter name: "id", in: :path, description: "Loadout id", schema: {type: :string, format: :uuid}

    delete("Destroy Loadout") do
      operationId "destroyLoadout"
      tags "Loadouts"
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
    @loadout = create(:vehicle_loadout, user: @user)
  end

  test "DELETE /loadouts/:id grounds the ships flying it" do
    vehicle = create(:vehicle, user: @user, model: @loadout.model)
    vehicle.update!(active_loadout: @loadout)
    sign_in @user

    travel 1.minute do
      assert_api_response :delete, 200, path_params: {id: @loadout.id}

      vehicle.reload
      assert_nil vehicle.active_loadout_id
      assert_in_delta Time.current, vehicle.updated_at, 1.second
    end
    assert_not VehicleLoadout.exists?(@loadout.id)
  end

  test "DELETE /loadouts/:id returns 404 for another player's loadout" do
    sign_in create(:user)

    assert_api_response :delete, 404, path_params: {id: @loadout.id}
  end

  test "DELETE /loadouts/:id returns 401 when not signed in" do
    assert_api_response :delete, 401, path_params: {id: @loadout.id}
  end
end
