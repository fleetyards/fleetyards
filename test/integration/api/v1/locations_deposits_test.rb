# frozen_string_literal: true

require "openapi_helper"

class Api::V1::LocationsDepositsTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/locations/{slug}/deposits" do
    get("Location deposits") do
      operationId "locationDeposits"
      tags "Locations"
      produces "application/json"

      parameter name: "slug", in: :path, schema: {type: :string}, required: true

      response(200, "successful") do
        schema ::V1::Schemas::Mining::LocationDepositsList
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    @arial = create(:location, name: "Arial", kind: "moon")
    iron = create(:ore, sc_key: "iron_ore", name: "Iron (Ore)")
    hadanite = create(:ore, sc_key: "minableelement_fps_hadanite", name: "Hadanite")

    rare = create(:deposit_build, name: "Iron (Ore)", category: "ship")
    common = create(:deposit_build, name: "Quartz (Raw)", category: "ship")
    hand = create(:deposit_build, name: "Hadanite", category: "hand", setting: nil,
      scu_min: 0.0019, scu_max: 0.0062, mass_min: 0.1032, mass_max: 0.4512)

    create(:deposit_ore, deposit_build: rare, ore: iron)
    create(:deposit_ore, deposit_build: hand, ore: hadanite, min_percentage: 50)

    create(:deposit_spawn, deposit_build: hand, location: @arial, share: 0.5)
    create(:deposit_spawn, deposit_build: rare, location: @arial, share: 0.1)
    create(:deposit_spawn, deposit_build: common, location: @arial, share: 0.4)
    create(:deposit_spawn, deposit_build: common, provider_key: "hpp_elsewhere", share: 0.9)
  end

  test "GET /locations/{slug}/deposits lists the rocks there by tool, most common first" do
    assert_api_response :get, 200, params: {slug: @arial.slug} do
      assert_equal ["Quartz (Raw)", "Iron (Ore)", "Hadanite"], parsed_body.pluck("name")
      assert_equal [0.4, 0.1, 0.5], parsed_body.pluck("share")
      assert_equal [0.0019, 0.0062, 0.1032, 0.4512], parsed_body.third.values_at("scuMin", "scuMax", "massMin", "massMax")
      assert_nil parsed_body.first["scuMax"]
      assert_equal [["iron-ore", 44.0, 100.0]], parsed_body.second["ores"].map { |ore| ore.values_at("slug", "minPercentage", "maxPercentage") }
    end
  end

  test "GET /locations/{slug}/deposits answers 404 for a place nothing lists" do
    assert_api_response :get, 404, params: {slug: "nowhere"}
  end
end
