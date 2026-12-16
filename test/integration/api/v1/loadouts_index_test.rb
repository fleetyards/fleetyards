# frozen_string_literal: true

require "openapi_helper"

class Api::V1::LoadoutsIndexTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/loadouts" do
    get("List Loadouts") do
      operationId "loadouts"
      tags "Loadouts"
      produces "application/json"

      parameter name: "modelId", in: :query, required: false, description: "Only the loadouts for this model",
        schema: {type: :string, format: :uuid}

      security [
        {SessionCookie: []},
        {Oauth2: ["hangar", "hangar:read"]},
        {OpenId: ["hangar", "hangar:read"]}
      ]

      response(200, "successful") do
        schema ::V1::Schemas::Vehicles::VehicleLoadoutsList
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    @user = create(:user)
    @model = create(:model, production_status: "flight-ready")
  end

  test "GET /loadouts lists the player's loadouts, with no ship of the model in their hangar" do
    mine = create(:vehicle_loadout, user: @user, model: @model)
    create(:vehicle_loadout, model: @model)
    sign_in @user

    assert_api_response :get, 200 do
      assert_equal [mine.id], parsed_body.pluck("id")
      assert_equal false, parsed_body.first["active"]
    end
  end

  test "GET /loadouts says which loadouts one of the player's ships flies" do
    flown = create(:vehicle_loadout, user: @user, model: @model, name: "Flown")
    create(:vehicle_loadout, user: @user, model: @model, name: "Idle")
    create(:vehicle, user: @user, model: @model).update!(active_loadout: flown)
    sign_in @user

    assert_api_response :get, 200 do
      assert_equal({"Flown" => true, "Idle" => false}, parsed_body.to_h { |loadout| [loadout["name"], loadout["active"]] })
    end
  end

  test "GET /loadouts narrows to one model" do
    mine = create(:vehicle_loadout, user: @user, model: @model)
    create(:vehicle_loadout, user: @user)
    sign_in @user

    assert_api_response :get, 200, params: {modelId: @model.id} do
      assert_equal [mine.id], parsed_body.pluck("id")
    end
  end

  test "GET /loadouts returns 401 when not signed in" do
    assert_api_response :get, 401
  end

  test "GET /loadouts with OAuth bearer token" do
    assert_api_response :get, 200, headers: oauth_headers_for(@user, scopes: ["hangar", "hangar:read"])
  end
end
