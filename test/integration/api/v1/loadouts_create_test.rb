# frozen_string_literal: true

require "openapi_helper"

class Api::V1::LoadoutsCreateTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/loadouts" do
    post("Create Loadout") do
      operationId "createLoadout"
      tags "Loadouts"
      consumes "application/json"
      produces "application/json"

      request_body required: true, schema: ::V1::Schemas::Inputs::LoadoutCreateInput

      security [
        {SessionCookie: []},
        {Oauth2: ["hangar", "hangar:write"]},
        {OpenId: ["hangar", "hangar:write"]}
      ]

      response(201, "successful") do
        schema ::V1::Schemas::Vehicles::VehicleLoadout
      end

      response(400, "validation error") do
        schema ::Shared::V1::Schemas::ValidationError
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

  test "POST /loadouts saves a loadout for a model nobody in the hangar flies" do
    model_module = create(:model_module)
    create(:module_hardpoint, model: @model, model_module:, slot: "hardpoint_module")
    sign_in @user

    assert_api_response :post, 201, body: {
      modelId: @model.id,
      kind: "fleetyards",
      items: [{slotPath: "hardpoint_module", itemType: "ModelModule", itemId: model_module.id}]
    } do
      assert_equal @model.id, parsed_body["modelId"]
      assert_equal [model_module.id], parsed_body["items"].pluck("itemId")
      refute parsed_body["public"]
    end

    assert_equal [@user.id, @model.id], VehicleLoadout.find(parsed_body["id"]).then { |loadout| [loadout.user_id, loadout.model_id] }
  end

  test "POST /loadouts keeps a paint of the model with the loadout" do
    paint = create(:model_paint, :with_store_image, model: @model, name: "Nightbreak")
    sign_in @user

    assert_api_response :post, 201, body: {modelId: @model.id, kind: "fleetyards", modelPaintId: paint.id} do
      assert_equal [paint.id, "Nightbreak"], parsed_body["paint"].values_at("id", "name")
      assert parsed_body.dig("paint", "storeImage", "url").present?
    end
  end

  test "POST /loadouts refuses a paint of another model" do
    sign_in @user

    assert_api_response :post, 400, body: {modelId: @model.id, kind: "fleetyards", modelPaintId: create(:model_paint).id}
  end

  test "POST /loadouts refuses a model that is not flight-ready" do
    @model.update!(production_status: "in-concept")
    sign_in @user

    assert_api_response :post, 400, body: {modelId: @model.id, kind: "fleetyards"}
  end

  test "POST /loadouts refuses a model that does not exist" do
    sign_in @user

    assert_api_response :post, 400, body: {modelId: SecureRandom.uuid, kind: "fleetyards"}
  end

  test "POST /loadouts refuses a fitting for a model that does not exist" do
    sign_in @user

    assert_api_response :post, 400, body: {
      modelId: SecureRandom.uuid,
      kind: "fleetyards",
      items: [{slotPath: "hardpoint_module", itemType: "ModelModule", itemId: SecureRandom.uuid}]
    }
  end

  test "POST /loadouts returns 401 when not signed in" do
    assert_api_response :post, 401, body: {modelId: @model.id, kind: "fleetyards"}
  end

  test "POST /loadouts with OAuth bearer token" do
    assert_api_response :post, 201,
      headers: oauth_headers_for(@user, scopes: ["hangar", "hangar:write"]),
      body: {modelId: @model.id, kind: "fleetyards"}
  end
end
