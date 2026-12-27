# frozen_string_literal: true

require "openapi_helper"

class Api::V1::ModelsSystemLoadoutsSlotsTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/models/{slug}/system-loadouts/{id}/slots" do
    parameter name: "slug", in: :path, schema: {type: :string}, description: "Model slug", required: true
    parameter name: "id", in: :path, description: "Loadout id", schema: {type: :string, format: :uuid}

    get("Model System Loadout Slots") do
      operationId "modelSystemLoadoutSlots"
      tags "Models"
      produces "application/json"

      response(200, "successful") do
        schema ::V1::Schemas::Loadouts::LoadoutSlotList
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    @model = create(:model, production_status: "flight-ready")
    stock = create(:component, name: "Stock Plant", component_type: "PowerPlant", category: "powerplant", size: "1")
    special = create(:component, name: "Special Plant", component_type: "PowerPlant", category: "powerplant", size: "1")
    create(:hardpoint, parent: @model, sc_name: "hardpoint_power_plant", source: :game_files,
      types: ["PowerPlant"], min_size: 1, max_size: 1, component: stock)
    @loadout = create(:vehicle_loadout, :system, model: @model,
      item_list: [{slot_path: "hardpoint_power_plant", item_type: "Component", item_id: special.id}])
  end

  test "GET /models/:slug/system-loadouts/:id/slots names the parts it fits" do
    assert_api_response :get, 200, path_params: {slug: @model.slug, id: @loadout.id} do
      assert_equal "Special Plant", parsed_body.sole.dig("fitted", "name")
    end
  end

  test "GET /models/:slug/system-loadouts/:id/slots still reads one the game dropped" do
    @loadout.update_columns(sc_version: nil)

    assert_api_response :get, 200, path_params: {slug: @model.slug, id: @loadout.id}
  end

  test "GET /models/:slug/system-loadouts/:id/slots returns 404 for a player's loadout" do
    own = create(:vehicle_loadout, :fleetyards, model: @model, public: true)

    assert_api_response :get, 404, path_params: {slug: @model.slug, id: own.id}
  end
end
