# frozen_string_literal: true

require "openapi_helper"

class Api::V1::ModelsSalvageShipsTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  ARM = {
    "salvage" => {
      "fracture" => {"min_radius" => 1.0, "max_radius" => 23.4, "time_per_metre" => 2.08},
      "disintegration" => {"max_radius" => 18.0, "time_per_metre" => 3.64, "resource" => "Construction Rubble"}
    }
  }.freeze

  FILLER = {"salvage" => {"crates" => {"max_size" => 8, "min_size" => 8, "fill_time_per_scu" => 1.2}}}.freeze

  api_path "/models/salvage-ships" do
    get("Salvage Ships") do
      operationId "salvageShips"
      tags "Models"
      produces "application/json"

      response(200, "successful") do
        schema ::V1::Schemas::Models::Salvage::ModelSalvageShips
      end
    end
  end

  test "GET /models/salvage-ships lists every ship with a structural salvage arm and its limits" do
    salvation = create(:model, name: "Salvation")
    create(:hardpoint, parent: salvation, source: :game_files, component: create(:component, type_data: ARM))
    create(:model, name: "Gladius")

    assert_api_response :get, 200 do
      assert_equal [salvation.slug], parsed_body["salvagers"].pluck("slug")
      assert_in_delta 18.0, parsed_body["salvagers"].first["disintegrationMaxRadius"]
      assert_in_delta 23.4, parsed_body["salvagers"].first["fractureMaxRadius"]
    end
  end

  test "GET /models/salvage-ships prices the rubble as what it refines into, and RMC for a scraper" do
    materials = create(:commodity, name: "Construction Materials")
    rubble = create(:commodity, name: "Construction Rubble", refines_into: materials)
    rmc = create(:commodity, name: "Recycled Material Composite", sc_key: SalvageReach::RMC_KEY)
    create(:item_price, item: materials, price_type: :buy, price: 9800)
    create(:item_price, item: materials, price_type: :buy, price: 10_023)
    create(:item_price, item: rmc, price_type: :buy, price: 10_710)
    create(:item_price, item: rmc, price_type: :sell, price: 8_000)

    salvation = create(:model, name: "Salvation")
    create(:hardpoint, parent: salvation, source: :game_files, component: create(:component, type_data: ARM))
    create(:hardpoint, parent: salvation, source: :game_files, component: create(:component, type_data: FILLER))

    assert_api_response :get, 200 do
      found = parsed_body["salvagers"].first["materials"]

      assert_equal %w[disintegration scraping], found.pluck("source")
      assert_equal [rubble.slug, rmc.slug], found.pluck("slug")
      assert_equal [materials.slug, rmc.slug], found.pluck("soldSlug")
      assert_equal [10_023.0, 10_710.0], found.pluck("price")
    end
  end

  test "GET /models/salvage-ships keeps the raw material when what it refines into is not in the current build" do
    retired = create(:commodity, name: "Construction Materials", with_build: false)
    rubble = create(:commodity, name: "Construction Rubble", refines_into: retired)
    create(:item_price, item: retired, price_type: :buy, price: 10_023)
    salvation = create(:model, name: "Salvation")
    create(:hardpoint, parent: salvation, source: :game_files, component: create(:component, type_data: ARM))

    assert_api_response :get, 200 do
      found = parsed_body["salvagers"].first["materials"].first

      assert_equal rubble.slug, found["soldSlug"]
      assert_nil found["price"]
    end
  end

  test "GET /models/salvage-ships names no scraping for a ship without a filler station" do
    create(:commodity, name: "Recycled Material Composite", sc_key: SalvageReach::RMC_KEY)
    salvation = create(:model, name: "Salvation")
    create(:hardpoint, parent: salvation, source: :game_files, component: create(:component, type_data: ARM))

    assert_api_response :get, 200 do
      assert_empty parsed_body["salvagers"].first["materials"]
    end
  end

  test "GET /models/salvage-ships is empty without any salvage arm" do
    create(:model)

    assert_api_response :get, 200 do
      assert_empty parsed_body["salvagers"]
    end
  end
end
