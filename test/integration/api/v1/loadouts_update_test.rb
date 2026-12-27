# frozen_string_literal: true

require "openapi_helper"

class Api::V1::LoadoutsUpdateTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/loadouts/{id}" do
    parameter name: "id", in: :path, description: "Loadout id", schema: {type: :string, format: :uuid}

    put("Update Loadout") do
      operationId "updateLoadout"
      tags "Loadouts"
      consumes "application/json"
      produces "application/json"

      request_body required: true, schema: ::V1::Schemas::Inputs::VehicleLoadoutInput

      security [
        {SessionCookie: []},
        {Oauth2: ["hangar", "hangar:write"]},
        {OpenId: ["hangar", "hangar:write"]}
      ]

      response(200, "successful") do
        schema ::V1::Schemas::Vehicles::VehicleLoadout
      end

      response(400, "validation error") do
        schema ::Shared::V1::Schemas::ValidationError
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

  test "PUT /loadouts/:id renames and shares the loadout" do
    sign_in @user

    assert_api_response :put, 200, path_params: {id: @loadout.id}, body: {name: "Bounty fit", public: true} do
      assert_equal "Bounty fit", parsed_body["name"]
      assert parsed_body["public"]
    end
  end

  test "PUT /loadouts/:id touches the ships flying it" do
    vehicle = create(:vehicle, user: @user, model: @loadout.model)
    vehicle.update!(active_loadout: @loadout)
    sign_in @user

    travel 1.minute do
      assert_api_response :put, 200, path_params: {id: @loadout.id}, body: {name: "Bounty fit"}

      assert_in_delta Time.current, vehicle.reload.updated_at, 1.second
    end
  end

  test "PUT /loadouts/:id refuses a name the player gave another loadout for the model" do
    create(:vehicle_loadout, user: @user, model: @loadout.model, name: "Taken")
    sign_in @user

    assert_api_response :put, 400, path_params: {id: @loadout.id}, body: {name: "Taken"}
  end

  test "PUT /loadouts/:id returns 404 for another player's loadout" do
    sign_in create(:user)

    assert_api_response :put, 404, path_params: {id: @loadout.id}, body: {name: "Mine now"}
  end

  test "PUT /loadouts/:id returns 401 when not signed in" do
    assert_api_response :put, 401, path_params: {id: @loadout.id}, body: {name: "Mine now"}
  end

  test "PUT /loadouts/:id lists a fleetyards loadout, apart from its visibility" do
    loadout = create(:vehicle_loadout, :fleetyards, user: @user, model: @loadout.model)
    sign_in @user

    assert_api_response :put, 200, path_params: {id: loadout.id}, body: {listed: true} do
      assert_equal [true, false], parsed_body.values_at("listed", "public")
    end
    assert_predicate loadout.reload, :listed?
  end

  test "PUT /loadouts/:id refuses to list a linked build" do
    sign_in @user

    assert_api_response :put, 400, path_params: {id: @loadout.id}, body: {listed: true}
    assert_not_predicate @loadout.reload, :listed?
  end
end
