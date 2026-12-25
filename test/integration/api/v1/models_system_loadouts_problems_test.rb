# frozen_string_literal: true

require "openapi_helper"

class Api::V1::ModelsSystemLoadoutsProblemsTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/models/{slug}/system-loadouts/{id}/problems" do
    parameter name: "slug", in: :path, schema: {type: :string}, description: "Model slug", required: true
    parameter name: "id", in: :path, description: "Loadout id", schema: {type: :string, format: :uuid}

    get("Model System Loadout Problems") do
      operationId "modelSystemLoadoutProblems"
      tags "Models"
      description "The parts a player's own copy could not keep, as only the game fits them"
      produces "application/json"

      response(200, "successful") do
        schema ::V1::Schemas::Loadouts::LoadoutItemProblemList
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    @model = create(:model, production_status: "flight-ready")
    @loadout = create(:vehicle_loadout, :system, model: @model)
  end

  test "GET /models/:slug/system-loadouts/:id/problems names what a copy could not keep" do
    part = create(:component, name: "Game Only")
    @loadout.update!(item_list: [{slot_path: "hardpoint_gone", item_type: "Component", item_id: part.id}])

    assert_api_response :get, 200, path_params: {slug: @model.slug, id: @loadout.id} do
      assert_equal ["Game Only", "slot_unknown"], parsed_body.sole.values_at("itemName", "code")
    end
  end

  test "GET /models/:slug/system-loadouts/:id/problems returns 404 for an unknown loadout" do
    assert_api_response :get, 404, path_params: {slug: @model.slug, id: SecureRandom.uuid}
  end
end
