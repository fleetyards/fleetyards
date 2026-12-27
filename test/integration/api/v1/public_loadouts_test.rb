# frozen_string_literal: true

require "openapi_helper"

class Api::V1::PublicLoadoutsTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  INDEX = "/public/loadouts"
  SHOW = "/public/loadouts/{id}"
  SLOTS = "/public/loadouts/{id}/slots"
  PROBLEMS = "/public/loadouts/{id}/problems"

  openapi_schema :"v1/schema"

  api_path INDEX do
    get("Public Loadouts") do
      operationId "publicLoadouts"
      tags "PublicLoadouts"
      produces "application/json"

      parameter "$ref": "#/components/parameters/PageParameter"
      parameter name: "perPage", in: :query, schema: {type: :string, default: VehicleLoadout.default_per_page}, required: false
      parameter name: "q", in: :query,
        schema: ::V1::Schemas::Queries::ListedLoadoutQuery,
        style: :deepObject,
        explode: true,
        required: false

      response(200, "successful") do
        schema ::V1::Schemas::Loadouts::ListedLoadouts
      end
    end
  end

  api_path SHOW do
    parameter name: "id", in: :path, schema: {type: :string, format: :uuid}, description: "Loadout id", required: true

    get("Public Loadout") do
      operationId "publicLoadout"
      tags "PublicLoadouts"
      produces "application/json"

      response(200, "successful") { schema ::V1::Schemas::Loadouts::ListedLoadout }
      response(404, "not found") { schema ::Shared::V1::Schemas::StandardError }
    end
  end

  api_path SLOTS do
    parameter name: "id", in: :path, schema: {type: :string, format: :uuid}, description: "Loadout id", required: true

    get("Public Loadout Slots") do
      operationId "publicLoadoutSlots"
      tags "PublicLoadouts"
      produces "application/json"

      response(200, "successful") { schema ::V1::Schemas::Loadouts::LoadoutSlotList }
      response(404, "not found") { schema ::Shared::V1::Schemas::StandardError }
    end
  end

  api_path PROBLEMS do
    parameter name: "id", in: :path, schema: {type: :string, format: :uuid}, description: "Loadout id", required: true

    get("Public Loadout Problems") do
      operationId "publicLoadoutProblems"
      tags "PublicLoadouts"
      produces "application/json"

      response(200, "successful") { schema ::V1::Schemas::Loadouts::LoadoutItemProblemList }
      response(404, "not found") { schema ::Shared::V1::Schemas::StandardError }
    end
  end

  setup do
    @owner = create(:user, public_hangar: false)
    @model = create(:model, production_status: "flight-ready")
    @stock = create(:component, name: "Stock Plant", component_type: "PowerPlant", category: "powerplant", size: "1")
    @upgrade = create(:component, name: "Better Plant", component_type: "PowerPlant", category: "powerplant", size: "1")
    @port = create(:hardpoint, parent: @model, sc_name: "hardpoint_power_plant", source: :game_files,
      types: ["PowerPlant"], min_size: 1, max_size: 1, component: @stock)
    @loadout = create(:vehicle_loadout, :fleetyards, user: @owner, model: @model, name: "Hauler", listed: true,
      item_list: [{slot_path: "hardpoint_power_plant", item_type: "Component", item_id: @upgrade.id}])
  end

  test "GET /public/loadouts lists a listed loadout with its ship and its owner" do
    assert_api_response :get, 200, api_path: INDEX do
      item = parsed_body["items"].sole
      assert_equal @loadout.id, item["id"]
      assert_equal @model.slug, item.dig("model", "slug")
      assert_equal({"username" => @owner.username, "publicHangar" => false}, item["owner"])
    end
  end

  test "GET /public/loadouts leaves out what nobody listed, public ones and the game's own included" do
    create(:vehicle_loadout, :fleetyards, model: @model, public: true)
    create(:vehicle_loadout, model: @model, public: true)
    create(:vehicle_loadout, :system, model: @model)
    create(:vehicle_loadout, :fleetyards, model: create(:model, production_status: "flight-ready", hidden: true), listed: true)

    assert_api_response :get, 200, api_path: INDEX do
      assert_equal [@loadout.id], parsed_body["items"].pluck("id")
    end
  end

  test "GET /public/loadouts says nothing about the owner's ships" do
    @loadout.update!(public: true)
    create(:vehicle, user: @owner, model: @model).update!(active_loadout: @loadout)

    assert_api_response :get, 200, api_path: INDEX do
      assert_equal [false, false], parsed_body["items"].sole.values_at("active", "public")
    end
  end

  test "GET /public/loadouts filters by ship and by name" do
    other = create(:vehicle_loadout, :fleetyards, model: create(:model, production_status: "flight-ready"), name: "Racer", listed: true)

    assert_api_response :get, 200, api_path: INDEX, params: {q: {"modelSlugEq" => other.model.slug}} do
      assert_equal [other.id], parsed_body["items"].pluck("id")
    end
    assert_api_response :get, 200, api_path: INDEX, params: {q: {"nameCont" => "haul"}} do
      assert_equal [@loadout.id], parsed_body["items"].pluck("id")
    end
  end

  test "GET /public/loadouts lists the last changed first, or as asked" do
    @loadout.update_columns(updated_at: 2.days.ago)
    newer = create(:vehicle_loadout, :fleetyards, model: @model, name: "Zoomer", listed: true)

    assert_api_response :get, 200, api_path: INDEX do
      assert_equal [newer.id, @loadout.id], parsed_body["items"].pluck("id")
    end
    assert_api_response :get, 200, api_path: INDEX, params: {q: {"sorts" => ["name asc"]}} do
      assert_equal [@loadout.id, newer.id], parsed_body["items"].pluck("id")
    end
  end

  test "GET /public/loadouts carries the figure of the fitting" do
    @loadout.loadout_stats.delete_all
    LoadoutStat.create!(fitting: @loadout, environment: ::ScData::Source.current.environment, version: "1", burst_dps: 1234.5)

    assert_api_response :get, 200, api_path: INDEX do
      assert_in_delta 1234.5, parsed_body["items"].sole["burstDps"]
    end
  end

  test "GET /public/loadouts/:id returns the loadout with what is fitted" do
    assert_api_response :get, 200, api_path: SHOW, path_params: {id: @loadout.id} do
      assert_equal [@upgrade.id], parsed_body["items"].pluck("itemId")
    end
  end

  test "GET /public/loadouts/:id is gone once the owner takes it off the page" do
    @loadout.update!(listed: false, public: true)

    [SHOW, SLOTS, PROBLEMS].each do |api_path|
      assert_api_response :get, 404, api_path:, path_params: {id: @loadout.id}
    end
  end

  test "GET /public/loadouts/:id/slots reads the fitting" do
    assert_api_response :get, 200, api_path: SLOTS, path_params: {id: @loadout.id} do
      assert_includes response.body, "Better Plant"
    end
  end

  test "GET /public/loadouts/:id/problems names what the build no longer takes" do
    @port.build.update!(max_size: 0)

    assert_api_response :get, 200, api_path: PROBLEMS, path_params: {id: @loadout.id} do
      assert_equal ["hardpoint_power_plant"], parsed_body.pluck("slotPath")
    end
  end
end
