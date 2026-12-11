# frozen_string_literal: true

require "openapi_helper"

class Api::V1::CommoditiesShowTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/commodities/{slug}" do
    get("Commodity detail") do
      operationId "commodity"
      tags "Commodities"
      produces "application/json"

      parameter name: :slug, in: :path, schema: {type: :string}, required: true

      response(200, "successful") do
        schema ::V1::Schemas::CommodityDetail
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    @gold = create(:commodity, name: "Gold", commodity_type: "metal")
  end

  test "GET /commodities/{slug} returns the commodity" do
    assert_api_response :get, 200, params: {slug: @gold.slug} do
      assert_equal "Gold", parsed_body["name"]
      assert_equal "gold", parsed_body["slug"]
      assert_equal "metal", parsed_body["commodityType"]
    end
  end

  # The whole point of the endpoint: the detail page opens on the terminals and
  # the two figures, and reducing the arrays client-side is what the scalars
  # exist to avoid.
  test "GET /commodities/{slug} carries the terminals and the best of each direction" do
    create(:item_price, item: @gold, price_type: :buy, location: "Area18 TDD", price: 6_100)
    create(:item_price, item: @gold, price_type: :buy, location: "Lorville CBD", price: 5_900)
    create(:item_price, item: @gold, price_type: :sell, location: "Area18 TDD", price: 6_450)

    assert_api_response :get, 200, params: {slug: @gold.slug} do
      assert_equal 6_100.0, parsed_body["buyPrice"]
      assert_equal 6_450.0, parsed_body["sellPrice"]
      assert_equal ["Area18 TDD", "Lorville CBD"],
        parsed_body["availability"]["boughtAt"].map { |price| price["location"] }
    end
  end

  # Null rather than zero, and the page turns that into a sentence. Half the
  # catalogue is priced nowhere, so this is the common case, not the edge.
  test "GET /commodities/{slug} leaves both prices null when nothing trades it" do
    assert_api_response :get, 200, params: {slug: @gold.slug} do
      assert_nil parsed_body["buyPrice"]
      assert_nil parsed_body["sellPrice"]
      assert_empty parsed_body["availability"]["boughtAt"]
    end
  end

  # Unscoped by build, unlike the list. An inventory ledger entry can point at a
  # commodity a later patch dropped, so the link has to keep resolving -- and
  # `retired` is what tells the page not to render the figures as current.
  test "GET /commodities/{slug} still resolves a commodity the current build dropped" do
    dropped = create(:commodity, name: "Astatine", version: "0.0.1-live.1")

    assert_api_response :get, 200, params: {slug: dropped.slug} do
      assert_equal "Astatine", parsed_body["name"]
      assert parsed_body["retired"]
    end
  end

  # A load writes the build and leaves the row alone when no fact on it changed,
  # so the row alone cannot key the fragment.
  test "GET /commodities/{slug} picks up a build a load wrote after it was cached" do
    dropped = create(:commodity, name: "Astatine", version: "0.0.1-live.1")

    with_fragment_caching do
      assert_api_response :get, 200, params: {slug: dropped.slug} do
        assert parsed_body["retired"]
      end

      travel 1.second do
        create(:commodity_build, commodity: dropped, name: "Astatine Ore")
      end

      assert_api_response :get, 200, params: {slug: dropped.slug} do
        assert_not parsed_body["retired"]
        assert_equal "Astatine Ore", parsed_body["name"]
      end
    end
  end

  test "GET /commodities/{slug} lists the raw forms that refine into it" do
    create(:commodity, name: "Gold (Raw)", refines_into: @gold)
    create(:commodity, name: "Gold (Ore)", refines_into: @gold)
    create(:commodity, name: "Gold (Old Ore)", refines_into: @gold, version: "0.0.1-live.1")

    assert_api_response :get, 200, params: {slug: @gold.slug} do
      assert_equal ["Gold (Ore)", "Gold (Raw)"], parsed_body["refinedFrom"].map { |source| source["name"] }
      assert_nil parsed_body["refinesInto"]
    end
  end

  test "GET /commodities/{slug} orders refinedFrom by the names the build carries" do
    renamed = create(:commodity, name: "Zzz Column", refines_into: @gold)
    create(:commodity, name: "Mmm Column", refines_into: @gold)
    renamed.build.update!(name: "Aaa Build")

    assert_api_response :get, 200, params: {slug: @gold.slug} do
      assert_equal ["Aaa Build", "Mmm Column"], parsed_body["refinedFrom"].map { |source| source["name"] }
    end
  end

  test "GET /commodities/{slug} leaves refinedFrom empty for a raw form" do
    ore = create(:commodity, name: "Gold (Ore)", refines_into: @gold)

    assert_api_response :get, 200, params: {slug: ore.slug} do
      assert_empty parsed_body["refinedFrom"]
      assert_equal @gold.slug, parsed_body["refinesInto"]["slug"]
    end
  end

  test "GET /commodities/{slug} lists the pictured containers it is hauled in, smallest first" do
    large = create(:cargo_container, :with_angled_view, :with_textured_holo, size: 8, commodities: [@gold])
    small = create(:cargo_container, :with_angled_view, size: 0.125, commodities: [@gold])
    create(:cargo_container, size: 1, commodities: [@gold])
    create(:cargo_container, :with_angled_view, size: 2)

    assert_api_response :get, 200, params: {slug: @gold.slug} do
      containers = parsed_body["containers"]

      assert_equal [small.sc_key, large.sc_key], containers.pluck("key")
      assert_equal [0.125, 8.0], containers.pluck("size")
      assert_equal %w[test.png test.png], containers.map { |container| container.dig("media", "angledView", "name") }
      assert_nil containers.first.dig("media", "holoTextured")
      assert_equal "plain.glb", containers.last.dig("media", "holoTextured", "name")
    end
  end

  test "GET /commodities/{slug} picks up a container pictured after it was cached" do
    container = create(:cargo_container, commodities: [@gold])

    with_fragment_caching do
      assert_api_response :get, 200, params: {slug: @gold.slug} do
        assert_empty parsed_body["containers"]
      end

      container.angled_view.attach(io: file_fixture("test.png").open, filename: "angled.png", content_type: "image/png")

      assert_api_response :get, 200, params: {slug: @gold.slug} do
        assert_equal [container.sc_key], parsed_body["containers"].pluck("key")
      end
    end
  end

  # A literal slug rather than a generated one: the factory names commodities
  # from Faker, which has drawn a name containing the probe string before.
  test "GET /commodities/{slug} 404s for a slug nobody has" do
    assert_api_response :get, 404, params: {slug: "no-such-commodity-at-all"}
  end
end
