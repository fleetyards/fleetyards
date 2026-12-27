# frozen_string_literal: true

require "openapi_helper"

class Api::V1::EquipmentTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/equipment" do
    get("Equipment list") do
      operationId "equipment"
      tags "Equipment"
      produces "application/json"

      parameter "$ref": "#/components/parameters/PageParameter"
      parameter name: "perPage", in: :query, schema: {type: :string, default: Equipment.default_per_page}, required: false
      parameter name: "q", in: :query,
        schema: ::V1::Schemas::Queries::EquipmentQuery,
        style: :deepObject,
        explode: true,
        required: false

      response(200, "successful") do
        schema ::V1::Schemas::Equipment::Equipments
      end
    end
  end

  setup do
    @rifle = create(:equipment, name: "P4-AR Rifle", item_type: "assault_rifle")
    @scope = create(:equipment, :attachment, name: "Omarof Scope")
    @magazine = create(:equipment, :magazine, name: "P4-AR Magazine")
  end

  # A picker sets equipment side by side, so the list carries the angled
  # render each is drawn at the same angle in, and no other view.
  test "GET /equipment carries only the angled view on the list" do
    @rifle.angled_view.attach(io: file_fixture("test.png").open, filename: "angled.png", content_type: "image/png")
    @rifle.top_view.attach(io: file_fixture("test.png").open, filename: "top.png", content_type: "image/png")

    assert_api_response :get, 200 do
      item = parsed_body["items"].find { |entry| entry["slug"] == @rifle.slug }

      assert_equal "angled.png", item.dig("media", "angledView", "name")
      assert_not item["media"].key?("topView")
      assert_not item["media"].key?("storeImage")
    end
  end

  test "GET /equipment lists visible equipment sorted by name" do
    assert_api_response :get, 200 do
      assert_equal ["Omarof Scope", "P4-AR Magazine", "P4-AR Rifle"], parsed_body["items"].map { |i| i["name"] }
    end
  end

  test "GET /equipment narrows to what one shop sells" do
    shop = Shop.create!(name: "Live Fire Weapons", location: create(:location, name: "Everus Harbor", kind: "station"))
    create(:item_price, item: @rifle, location: "Live Fire Weapons - Everus Harbor", price_type: "sell", time_range: nil, shop:)
    create(:item_price, item: @scope, location: "Live Fire Weapons - Area 18", price_type: "sell", time_range: nil)

    assert_api_response :get, 200, params: {q: {soldAtShop: shop.slug}} do
      assert_equal ["P4-AR Rifle"], parsed_body["items"].pluck("name")
    end
  end

  test "GET /equipment links a price to the shop and place it is at" do
    shop = Shop.create!(name: "Live Fire Weapons", location: create(:location, name: "Everus Harbor", kind: "station"))
    create(:item_price, item: @rifle, location: "Live Fire Weapons - Everus Harbor", price_type: "sell", time_range: nil, shop:)
    create(:item_price, item: @rifle, location: "Live Fire Weapons - Area 18", price_type: "sell", time_range: nil, price: 9_999)

    assert_api_response :get, 200 do
      sold_at = parsed_body["items"].find { |item| item["name"] == "P4-AR Rifle" }.dig("availability", "soldAt")

      linked = sold_at.find { |price| price["location"].end_with?("Everus Harbor") }
      assert_equal shop.slug, linked.dig("shop", "slug")
      assert_equal "Everus Harbor", linked.dig("shop", "location", "name")
      assert_nil sold_at.find { |price| price["location"].end_with?("Area 18") }["shop"]
    end
  end

  # Skins and NPC loadouts carry their own record but are not something a
  # player holds, so they stay out of the list a picker reads.
  test "GET /equipment leaves out hidden variants" do
    create(:equipment, :hidden, name: "P4-AR Rifle AI")

    assert_api_response :get, 200 do
      assert_equal 3, parsed_body["items"].count
    end
  end

  # Gear a later patch stopped shipping keeps its row, so a ledger entry made
  # against it still resolves -- but it should not be offered for a new one.
  test "GET /equipment leaves out gear the current patch no longer ships" do
    create(:equipment, name: "Retired Carbine", version: "0.0.1-live.1")

    assert_api_response :get, 200 do
      assert_not_includes parsed_body["items"].map { |i| i["name"] }, "Retired Carbine"
    end
  end

  test "GET /equipment includes older patches when currentVersion is false" do
    create(:equipment, name: "Retired Carbine", version: "0.0.1-live.1")

    assert_api_response :get, 200, params: {q: {"currentVersion" => false}} do
      assert_includes parsed_body["items"].map { |i| i["name"] }, "Retired Carbine"
    end
  end

  test "GET /equipment filters by equipmentTypeIn" do
    assert_api_response :get, 200, params: {q: {"equipmentTypeIn" => ["weapon_attachment"]}} do
      assert_equal ["Omarof Scope", "P4-AR Magazine"], parsed_body["items"].map { |i| i["name"] }
    end
  end

  test "GET /equipment filters by itemTypeIn" do
    assert_api_response :get, 200, params: {q: {"itemTypeIn" => ["magazine"]}} do
      assert_equal ["P4-AR Magazine"], parsed_body["items"].map { |i| i["name"] }
    end
  end

  test "GET /equipment filters by nameCont" do
    assert_api_response :get, 200, params: {q: {"nameCont" => "Omarof"}} do
      assert_equal ["Omarof Scope"], parsed_body["items"].map { |i| i["name"] }
    end
  end

  # `name` used to be aliased to `name_or_slug`, which made a search match
  # either and left ransack unable to sort by name at all. The search is its
  # own predicate now.
  test "GET /equipment searches name or slug with nameOrSlugCont" do
    assert_api_response :get, 200, params: {q: {"nameOrSlugCont" => "p4-ar-rif"}} do
      assert_equal ["P4-AR Rifle"], parsed_body["items"].map { |i| i["name"] }
    end
  end

  # Published clients searched the slug through `nameCont` while `name` was
  # aliased to `name_or_slug`, so it keeps doing that.
  test "GET /equipment still matches the slug through nameCont" do
    assert_api_response :get, 200, params: {q: {"nameCont" => "p4-ar-rif"}} do
      assert_equal ["P4-AR Rifle"], parsed_body["items"].map { |i| i["name"] }
    end
  end

  test "GET /equipment sorts by name descending" do
    assert_api_response :get, 200, params: {q: {"s" => "name desc"}} do
      assert_equal ["P4-AR Rifle", "P4-AR Magazine", "Omarof Scope"], parsed_body["items"].map { |i| i["name"] }
    end
  end

  # Across the whole result rather than the page: the sort is SQL, and a row
  # with no figure goes last whichever way round.
  test "GET /equipment sorts by a metric, putting items without one last" do
    create(:equipment, :armor, name: "Heavy Plate", damage_reduction: 40)
    create(:equipment, :armor, name: "Light Plate", damage_reduction: 10)

    assert_api_response :get, 200, params: {q: {"s" => "damageReduction desc"}, perPage: 2} do
      assert_equal ["Heavy Plate", "Light Plate"], parsed_body["items"].map { |i| i["name"] }
    end
  end

  test "GET /equipment filters by weaponClassIn, slotIn and a metric range" do
    create(:equipment, name: "Karna Rifle", weapon_class: "energy")
    create(:equipment, :armor, name: "Novikov Exploration Suit")

    assert_api_response :get, 200, params: {q: {"weaponClassIn" => ["energy"]}} do
      assert_equal ["Karna Rifle"], parsed_body["items"].map { |i| i["name"] }
    end

    assert_api_response :get, 200, params: {q: {"slotIn" => ["torso"], "damageReductionGteq" => 20}} do
      assert_equal ["Novikov Exploration Suit"], parsed_body["items"].map { |i| i["name"] }
    end
  end

  # Colourways share a name, so ordering by name alone left a run of equals in
  # whatever order Postgres chose per query -- a page boundary through it could
  # show one twice and skip the other.
  test "GET /equipment pages through items sharing a name without repeating one" do
    create(:equipment, name: "Concept Shirt", sc_key: "fio_shirt_01")
    create(:equipment, name: "Concept Shirt", sc_key: "fio_shirt_02")

    ids = [1, 2].flat_map do |page|
      get "/api/v1/equipment", params: {q: {"nameOrSlugCont" => "concept"}, perPage: 1, page:}
      response.parsed_body["items"].map { |item| item["id"] }
    end

    assert_equal 2, ids.uniq.size
  end

  # The labels are translated, so a fragment filled by a German reader must not
  # be what an English one is served.
  test "GET /equipment serves labels in each reader's language from the cache" do
    with_fragment_caching do
      get "/api/v1/equipment", params: {q: {"nameCont" => "P4-AR Rifle"}}, headers: {"Accept-Language" => "de"}
      german = response.parsed_body["items"].first["equipmentTypeLabel"]

      get "/api/v1/equipment", params: {q: {"nameCont" => "P4-AR Rifle"}}, headers: {"Accept-Language" => "en"}
      english = response.parsed_body["items"].first["equipmentTypeLabel"]

      assert_equal "Weapon", english
      refute_equal english, german
    end
  end

  test "GET /equipment exposes the armour stats the spec block carries" do
    create(:equipment, :armor, name: "Novikov Exploration Suit")

    assert_api_response :get, 200 do
      suit = parsed_body["items"].find { |i| i["name"] == "Novikov Exploration Suit" }

      assert_equal "torso", suit["slot"]
      assert_equal 25, suit["damageReduction"]
      assert_equal "-225 / 75 °C", suit["temperatureRating"]
      assert_equal "all", suit["backpackCompatibility"]
    end
  end

  test "GET /equipment carries what identifies an item in the game files and what it does" do
    stats = JSON.parse(file_fixture("equipment_stats.json").read)
    create(:equipment, name: "Everything Rifle", sc_ref: "8789e2b0-6754-4fbf-8ad1-6554599bb197", stats:)

    assert_api_response :get, 200 do
      rifle = parsed_body["items"].find { |i| i["name"] == "Everything Rifle" }

      assert_equal "8789e2b0-6754-4fbf-8ad1-6554599bb197", rifle["scRef"]
      assert_equal 40, rifle.dig("stats", "magazine", "size")
    end
  end

  test "GET /equipment exposes the fields the picker needs" do
    assert_api_response :get, 200 do
      rifle = parsed_body["items"].find { |i| i["name"] == "P4-AR Rifle" }

      assert_equal @rifle.id, rifle["id"]
      assert_equal "weapon", rifle["equipmentType"]
      assert_equal "assault_rifle", rifle["itemType"]
      assert_equal "2", rifle["size"]
    end
  end

  # The icon hangs off the manufacturer, so it moves nothing the equipment's own
  # cache key names -- see Manufacturer.artwork_version.
  test "GET /equipment serves a manufacturer icon replaced after the payload was cached" do
    manufacturer = create(:manufacturer, :with_icon)
    create(:equipment, name: "Arclight Sidearm", manufacturer:)

    with_fragment_caching do
      get "/api/v1/equipment", params: {q: {"nameCont" => "Arclight"}}
      cached_url = response.parsed_body["items"].first.dig("manufacturer", "icon", "url")

      manufacturer.icon.attach(
        Rack::Test::UploadedFile.new(Rails.root.join("test/fixtures/files/image.jpg"), "image/jpeg")
      )

      get "/api/v1/equipment", params: {q: {"nameCont" => "Arclight"}}

      assert_not_equal cached_url, response.parsed_body["items"].first.dig("manufacturer", "icon", "url")
    end
  end

  test "GET /equipment pages by perPage and offers its page sizes" do
    assert_api_response :get, 200, params: {perPage: 1} do
      assert_equal 1, parsed_body["items"].count
      assert_equal 1, parsed_body.dig("meta", "pagination", "perPage")
      assert_equal Equipment.per_page_steps, parsed_body.dig("meta", "pagination", "perPageSteps")
    end
  end
end
