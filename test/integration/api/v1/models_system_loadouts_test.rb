# frozen_string_literal: true

require "openapi_helper"

class Api::V1::ModelsSystemLoadoutsTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/models/{slug}/system-loadouts" do
    parameter name: "slug", in: :path, schema: {type: :string}, description: "Model slug", required: true

    get("Model System Loadouts") do
      operationId "modelSystemLoadouts"
      tags "Models"
      produces "application/json"

      response(200, "successful") do
        schema ::V1::Schemas::Vehicles::VehicleLoadoutsList
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    @model = create(:model, production_status: "flight-ready")
    @loadout = create(:vehicle_loadout, :system, model: @model, name: "Wikelo War Special")
  end

  test "GET /models/:slug/system-loadouts lists what the game ships on the model" do
    create(:vehicle_loadout, :system, model: create(:model))
    create(:vehicle_loadout, model: @model)

    assert_api_response :get, 200, path_params: {slug: @model.slug} do
      assert_equal [@loadout.id], parsed_body.pluck("id")
      assert_equal true, parsed_body.sole["system"]
    end
  end

  test "GET /models/:slug/system-loadouts leaves out one the game dropped" do
    @loadout.update_columns(sc_version: nil)

    assert_api_response :get, 200, path_params: {slug: @model.slug} do
      assert_empty parsed_body
    end
  end

  test "GET /models/:slug/system-loadouts does not say that somebody flies one" do
    create(:vehicle, model: @model).update!(active_loadout: @loadout)

    assert_api_response :get, 200, path_params: {slug: @model.slug} do
      assert_equal false, parsed_body.sole["active"]
    end
  end

  test "GET /models/:slug/system-loadouts names the contracts of the build in force that reward one" do
    @loadout.update!(sc_ref: "ship-ref")
    offered, retired, unreleased = ["Special Ship For Killing", "Old Trade", "Not Yet"].map { |name| create(:game_mission, name:) }
    [offered, retired, unreleased].each do |mission|
      create(:game_mission_reward, :item, build: mission.build, entity_class: "ship-ref")
    end
    retired.build.update!(version: "0.0.1")
    unreleased.build.update!(released: false)

    assert_api_response :get, 200, path_params: {slug: @model.slug} do
      assert_equal [{"slug" => offered.slug, "name" => "Special Ship For Killing"}], parsed_body.sole["contracts"]
    end
  end

  test "GET /models/:slug/system-loadouts names no contract for one nobody rewards" do
    create(:game_mission_reward, build: create(:game_mission).build)

    assert_api_response :get, 200, path_params: {slug: @model.slug} do
      assert_empty parsed_body.sole["contracts"]
    end
  end

  test "GET /models/:slug/system-loadouts returns 404 for an unknown model" do
    assert_api_response :get, 404, path_params: {slug: "no-such-ship"}
  end
end
