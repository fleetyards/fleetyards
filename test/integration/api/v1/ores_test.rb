# frozen_string_literal: true

require "openapi_helper"

class Api::V1::OresTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/ores" do
    get("Ores") do
      operationId "ores"
      tags "Ores"
      produces "application/json"

      parameter name: "category", in: :query, schema: ::V1::Schemas::Enums::MiningCategoryEnum, required: false

      response(200, "successful") do
        schema ::V1::Schemas::Mining::OresList
      end
    end
  end

  api_path "/ores/{slug}" do
    get("Ore detail") do
      operationId "ore"
      tags "Ores"
      produces "application/json"

      parameter name: "slug", in: :path, schema: {type: :string}, required: true

      response(200, "successful") do
        schema ::V1::Schemas::Mining::OreDetail
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    @commodity = create(:commodity, name: "Gold (Ore)")
    @gold = create(:ore, sc_key: "gold_ore", name: "Gold (Ore)", commodity: @commodity)
    @hadanite = create(:ore, sc_key: "minableelement_fps_hadanite", name: "Hadanite")

    @rock = create(:deposit_build, name: "Gold (Ore)", category: "ship", setting: "asteroid",
      scu_min: 7.0024, scu_max: 59.1567, mass_min: 1865.6, mass_max: 23_933.1)
    create(:deposit_ore, deposit_build: @rock, ore: @gold, min_percentage: 42, max_percentage: 90)

    @arial = create(:location, name: "Arial", kind: "moon")
    create(:deposit_spawn, deposit_build: @rock, location: @arial, share: 0.12)
    create(:deposit_spawn, deposit_build: @rock, provider_key: "hpp_aaronhalo", name: "Aaron Halo", share: 0.103)
    create(:deposit_spawn, deposit_build: @rock, provider_key: "hpp_lagrange_a", share: 0.2)

    hand_rock = create(:deposit_build, name: "Hadanite", category: "hand", setting: nil)
    create(:deposit_ore, deposit_build: hand_rock, ore: @hadanite, min_percentage: 50, max_percentage: 100)
  end

  test "GET /ores lists current ores by name, with the tools they are mined with" do
    create(:ore, name: "Gone (Ore)", version: nil, with_build: false)

    assert_api_response :get, 200 do
      assert_equal ["Gold (Ore)", "Hadanite"], parsed_body.pluck("name")
      assert_equal [["ship"], ["hand"]], parsed_body.pluck("categories")
      assert_equal [@commodity.slug, nil], parsed_body.map { |ore| ore["commodity"]&.fetch("slug") }
    end
  end

  test "GET /ores narrows to the ores mined with one tool" do
    assert_api_response :get, 200, params: {category: "hand"} do
      assert_equal ["hadanite"], parsed_body.pluck("slug")
    end
  end

  test "GET /ores/{slug} lists the rocks that carry it and where they spawn" do
    assert_api_response :get, 200, params: {slug: "gold-ore"} do
      rock = parsed_body["deposits"].sole

      assert_in_delta 0.5, parsed_body["resistance"]
      assert_equal ["ship", "asteroid", 42.0, 90.0], rock.values_at("category", "setting", "minPercentage", "maxPercentage")
      assert_equal [7.0024, 59.1567, 1865.6, 23_933.1], rock.values_at("scuMin", "scuMax", "massMin", "massMax")
      assert_equal ["Arial", "Aaron Halo"], rock["spawns"].pluck("name")
      assert_equal @arial.slug, rock["spawns"].first["location"]["slug"]
      assert_nil rock["spawns"].last["location"]
    end
  end

  test "GET /ores/{slug} answers 404 for a slug nothing carries" do
    assert_api_response :get, 404, params: {slug: "unobtainium"}
  end
end
