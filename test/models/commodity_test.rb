# frozen_string_literal: true

require "test_helper"

class CommodityTest < ActiveSupport::TestCase
  test "generates a slug from the name" do
    commodity = create(:commodity, name: "Agricium (Ore)")

    assert_equal "agricium-ore", commodity.slug
  end

  test "a build requires a name" do
    build = build(:commodity_build, name: nil)

    assert_not build.valid?
    assert_includes build.errors.attribute_names, :name
  end

  test "rejects a duplicate sc_key" do
    create(:commodity, sc_key: "items_commodities_gold")
    duplicate = build(:commodity, sc_key: "items_commodities_gold")

    assert_not duplicate.valid?
    assert_includes duplicate.errors.attribute_names, :sc_key
  end

  test "allows commodities without an sc_key" do
    commodity = build(:commodity, sc_key: nil)

    assert_predicate commodity, :valid?
  end

  test "can be referenced by an inventory ledger entry" do
    commodity = create(:commodity, name: "Gold")
    item = create(:fleet_inventory_item, item: commodity, name: nil, category: :commodity, unit: :scu)

    assert_equal "Gold", item.name
    assert_equal commodity, item.item
  end

  test "lists the types present in the table" do
    create(:commodity, commodity_type: "metal")
    create(:commodity, commodity_type: "metal")
    create(:commodity, commodity_type: "gas")
    create(:commodity, commodity_type: nil)

    assert_equal %w[gas metal], Commodity.commodity_types
  end

  # A type nothing in the current build carries is a filter that returns
  # nothing, so the options follow the same scope the list does.
  test "leaves a type only past builds carry out of the filter options" do
    create(:commodity, commodity_type: "metal")
    create(:commodity, commodity_type: "vice", version: "0.0.1-live.1")

    assert_equal %w[metal], Commodity.commodity_types
  end

  test "narrows to the build the game currently ships" do
    current = create(:commodity)
    dropped = create(:commodity, version: "0.0.1-live.1")

    assert_includes Commodity.current_version, current
    assert_not_includes Commodity.current_version, dropped
    assert_includes Commodity.current_version(false), dropped
  end

  # ItemPriceConcern, exercised here because a commodity is priced at every
  # terminal that trades it and so has the most rows of the three catalogues.
  test "reports the cheapest sale and the best-paid buy-back" do
    commodity = create(:commodity)
    create(:item_price, item: commodity, price_type: :buy, price: 30)
    create(:item_price, item: commodity, price_type: :buy, price: 12)
    create(:item_price, item: commodity, price_type: :sell, price: 44)
    create(:item_price, item: commodity, price_type: :sell, price: 50)

    assert_equal 30, commodity.buy_price
    assert_equal 44, commodity.sell_price
  end

  test "has no price for a direction nothing quotes" do
    commodity = create(:commodity)
    create(:item_price, item: commodity, price_type: :sell, price: 44)

    assert_nil commodity.buy_price
    assert_equal 44, commodity.sell_price
  end

  test "filters on the same best-paid buy-back it reports" do
    scrap = create(:commodity, name: "Scrap")
    create(:item_price, item: scrap, price_type: :buy, price: 5)
    create(:item_price, item: scrap, price_type: :buy, price: 40)
    quantanium = create(:commodity, name: "Quantanium")
    create(:item_price, item: quantanium, price_type: :buy, price: 20)
    create(:item_price, item: quantanium, price_type: :buy, price: 88)

    # Quantanium is admitted by its best-paid row, not held out by its lowest.
    assert_equal ["Quantanium"], Commodity.ransack(buy_price_gteq: "50").result.map(&:name)
    assert_equal ["Scrap"], Commodity.ransack(buy_price_lteq: "50").result.map(&:name)
  end

  # A joined filter would return the commodity once per matching price row.
  test "returns a commodity once however many of its prices match" do
    commodity = create(:commodity)
    create_list(:item_price, 3, item: commodity, price_type: :sell, price: 60)

    assert_equal 1, Commodity.ransack(sell_price_gteq: "10").result.count
  end

  test "keys the cached payload on the prices as well as the commodity" do
    commodity = create(:commodity)
    price = create(:item_price, item: commodity, price_type: :buy, price: 10)
    before = commodity.reload.item_prices_cache_key

    price.update!(price: 20)

    assert_not_equal before, commodity.reload.item_prices_cache_key
  end

  test "keys the cached payload on the price count, so a removal shows" do
    commodity = create(:commodity)
    create(:item_price, item: commodity, price_type: :buy, price: 10)
    price = create(:item_price, item: commodity, price_type: :buy, price: 20)
    before = commodity.reload.item_prices_cache_key

    price.destroy!

    assert_not_equal before, commodity.reload.item_prices_cache_key
  end

  test "destroys its prices with it" do
    commodity = create(:commodity)
    create(:item_price, item: commodity, price_type: :buy, price: 10)

    assert_difference -> { ItemPrice.count }, -1 do
      commodity.destroy!
    end
  end

  # Every test below makes the build **disagree** with the column. While both are
  # written they are identical, so a passing test would prove nothing about which
  # side answered.
  test "a commodity in the current build reads that build, and is not retired" do
    commodity = create(:commodity, name: "Column Name", commodity_type: "metal")
    commodity.build.update!(name: "Build Name", commodity_type: "gas")

    assert_not commodity.reload.retired?
    assert_equal "Build Name", commodity.name
    assert_equal "gas", commodity.commodity_type
  end

  # A dropped commodity still has to resolve to something: an inventory item can
  # point at one, and a hard delegation would leave it nameless.
  test "a retired commodity reads the last build that described it, and is marked" do
    commodity = create(:commodity, :without_build, name: "Column Name")
    create(:commodity_build, commodity:, version: "0.0.1-live.1", name: "Old Build Name")
    # Something else has to carry the configured build. With nothing loaded at
    # it, `ScData::Source#served` falls back to the newest build there is --
    # which in a test that creates exactly one is the very build it means to
    # call retired.
    create(:commodity_build, commodity: create(:commodity, :without_build),
      environment: ScData::Source.environment, version: ScData::Source.version)

    assert_predicate commodity.reload, :retired?
    assert_equal "Old Build Name", commodity.name
  end

  test "the current build wins over an earlier one" do
    commodity = create(:commodity, name: "Column Name")
    create(:commodity_build, commodity:, version: "0.0.1-live.1", name: "Old Build Name")
    commodity.build.update!(name: "Current Build Name")

    assert_equal "Current Build Name", commodity.reload.name
  end

  # A commodity every retained build has dropped lost its last build to
  # `prune_builds`, and still has to read.
  test "a commodity with no build at all has no facts" do
    commodity = create(:commodity, :without_build)

    assert_nil commodity.reload.name
    assert_nil commodity.commodity_type
    assert_predicate commodity, :retired?
  end

  test "a commodity only another environment has shipped reads that environment's build" do
    commodity = create(:commodity, :without_build)
    create(:commodity_build, commodity:, environment: "elsewhere", name: "Preview Ore")

    assert_equal "Preview Ore", commodity.reload.name
  end

  # Preloaded for a whole page of rows, so it has to come back as one build per
  # commodity rather than every build the environment retains.
  test "#last_build preloads only the newest build of each commodity" do
    commodity = create(:commodity, :without_build)
    travel_to(2.days.ago) { create(:commodity_build, commodity:, version: "0.0.1-live.1", name: "Oldest") }
    travel_to(1.day.ago) { create(:commodity_build, commodity:, version: "0.0.2-live.1", name: "Newer") }
    other = create(:commodity)

    rows = Commodity.where(id: [commodity.id, other.id]).includes(:last_build).index_by(&:id)

    assert_equal "Newer", rows[commodity.id].last_build.name
    assert_equal other.build, rows[other.id].last_build
    assert_equal 2, CommodityBuild.newest.where(commodity_id: [commodity.id, other.id]).count
  end

  test "#update_with_facts writes the correction to the build as well" do
    commodity = create(:commodity, name: "Wrong Name")

    assert commodity.update_with_facts(name: "Corrected Name", commodity_type: "gas")

    assert_equal "Corrected Name", commodity.build.reload.name
    assert_equal "gas", commodity.build.commodity_type
    assert_equal "Corrected Name", commodity.reload.name
  end

  test "#update_with_facts refuses a fact edit on a retired commodity" do
    commodity = create(:commodity, :without_build)
    old = create(:commodity_build, commodity:, version: "0.0.1-live.1", name: "Old Build Name")
    # As above: without a configured build to serve, the old one below is what
    # gets served and nothing is retired.
    create(:commodity_build, commodity: create(:commodity, :without_build),
      environment: ScData::Source.environment, version: ScData::Source.version)

    assert_not commodity.update_with_facts(name: "Corrected Name")

    assert_includes commodity.errors.details[:base], {error: :not_in_current_build}
    assert_equal "Old Build Name", old.reload.name
  end

  # The admin form sends every fact on every save, so a retired commodity has to
  # accept the ones it already has.
  test "#update_with_facts saves a retired commodity when its facts are unchanged" do
    commodity = create(:commodity, :without_build)
    create(:commodity_build, commodity:, version: "0.0.1-live.1", name: "Old Build Name", commodity_type: "metal")
    create(:commodity_build, commodity: create(:commodity, :without_build),
      environment: ScData::Source.environment, version: ScData::Source.version)

    assert commodity.reload.update_with_facts(name: "Old Build Name", commodity_type: "metal", uex_code: "FIXED")

    assert_equal "FIXED", commodity.reload.uex_code
  end

  test "#update_with_facts renames the slug along with the build" do
    commodity = create(:commodity, name: "Typo Ore")

    assert commodity.update_with_facts(name: "Corrected Ore")

    assert_equal "corrected-ore", commodity.reload.slug
  end

  test "#update_with_facts refuses a blank name" do
    commodity = create(:commodity, name: "Kept")

    assert_not commodity.update_with_facts(name: "")

    assert_includes commodity.errors.attribute_names, :name
    assert_equal "Kept", commodity.reload.name
  end

  test "filters on the name the build carries, not the column" do
    commodity = create(:commodity, name: "Column Name")
    commodity.build.update!(name: "Quantanium")

    assert_includes Commodity.with_facts.ransack(name_cont: "Quantanium").result, commodity
    assert_not_includes Commodity.with_facts.ransack(name_cont: "Column").result, commodity
  end

  test "filters on the type the build carries, not the column" do
    commodity = create(:commodity, commodity_type: "metal")
    commodity.build.update!(commodity_type: "gas")

    assert_includes Commodity.with_facts.ransack(commodity_type_eq: "gas").result, commodity
    assert_not_includes Commodity.with_facts.ransack(commodity_type_eq: "metal").result, commodity
  end

  test "sorts by the name the build carries, not the column" do
    first = create(:commodity, name: "Zzz Column")
    second = create(:commodity, name: "Aaa Column")
    first.build.update!(name: "Aaa Build")
    second.build.update!(name: "Zzz Build")

    result = Commodity.with_facts.ransack(sorts: "name asc").result

    assert_equal [first, second], result.to_a
  end

  # The fallback path, which is `currentVersion=false` and the admin list: a
  # commodity no build describes has to be findable by what its column says.
  # An older build's values answer for a retired commodity, the same order
  # `#facts` picks, so the two cannot disagree.
  test "the fallback join resolves a retired commodity to its last build" do
    commodity = create(:commodity, :without_build)
    create(:commodity_build, commodity:, version: "0.0.1-live.1", name: "Old Ore")

    assert_includes Commodity.with_facts(false).ransack(name_cont: "Old Ore").result, commodity
  end

  test "a description filter matches the text the build carries" do
    commodity = create(:commodity, description: "Mined in the belt")

    assert_includes Commodity.with_facts.ransack(description_cont: "belt").result, commodity
  end

  test "the facet lists the type the build carries, not the column" do
    commodity = create(:commodity, commodity_type: "metal")
    commodity.build.update!(commodity_type: "gas")

    assert_equal %w[gas], Commodity.commodity_types
  end

  test "#sold_at keeps one price per terminal when two terminals share a name" do
    commodity = create(:commodity)
    [100, 120].each do |price|
      create(:item_price, item: commodity, price_type: "sell", time_range: nil, price:,
        location: "TDD - Area 18", terminal: create(:terminal, name: "TDD - Area 18"))
    end
    create(:item_price, item: commodity, price_type: "sell", time_range: nil, price: 90, location: "Elsewhere")
    create(:item_price, item: commodity, price_type: "sell", time_range: nil, price: 95, location: "Elsewhere")

    assert_equal [90, 100, 120], commodity.sold_at.map(&:price)
  end

  test "#bought_at keeps a terminal's best-paid quote" do
    commodity = create(:commodity)
    terminal = create(:terminal, name: "TDD - Area 18")
    [80, 110].each do |price|
      create(:item_price, item: commodity, price_type: "buy", time_range: nil, price:, location: "TDD - Area 18", terminal:)
    end
    create(:item_price, item: commodity, price_type: "buy", time_range: nil, price: 95, location: "Elsewhere")

    assert_equal [110, 95], commodity.bought_at.map(&:price)
  end

  test "#bought_at orders terminals of one price by location" do
    commodity = create(:commodity)
    %w[Orison Area18 Lorville].each do |location|
      create(:item_price, item: commodity, price_type: "buy", time_range: nil, price: 100, location:)
    end

    assert_equal %w[Area18 Lorville Orison], commodity.bought_at.map(&:location)
  end
end
