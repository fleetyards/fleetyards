# frozen_string_literal: true

require "test_helper"

class OreTest < ActiveSupport::TestCase
  test "slugs a ship ore from its key" do
    assert_equal "gold-ore", create(:ore, sc_key: "gold_ore").slug
  end

  test "slugs a hand or vehicle ore without the tool its key is filed under" do
    assert_equal "hadanite", create(:ore, sc_key: "minableelement_fps_hadanite").slug
    assert_equal "beradom", create(:ore, sc_key: "minableelement_groundvehicle_beradom").slug
  end

  test "keeps the tool in the slug of a namesake from another tool" do
    create(:ore, sc_key: "minableelement_fps_carinite")
    vehicle = create(:ore, sc_key: "minableelement_groundvehicle_carinite")

    assert_equal "carinite-vehicle", vehicle.slug
    assert_equal "carinite-vehicle", vehicle.reload.tap(&:validate).slug
  end

  test "reads its facts through the current build" do
    ore = create(:ore, name: "Gold (Ore)", resistance: 0.5)

    assert_equal "Gold (Ore)", ore.name
    assert_in_delta 0.5, ore.resistance
  end

  test ".mined_with finds the ores a rock mined with that tool carries" do
    gold = create(:ore)
    hadanite = create(:ore)
    create(:deposit_ore, ore: gold, deposit_build: create(:deposit_build, category: "ship"))
    create(:deposit_ore, ore: hadanite, deposit_build: create(:deposit_build, category: "hand", setting: nil))

    assert_equal [gold], Ore.mined_with("ship").to_a
    assert_equal [hadanite], Ore.mined_with("hand").to_a
  end

  test ".categories lists each ore's tools in a fixed order" do
    gold = create(:ore)
    create(:deposit_ore, ore: gold, deposit_build: create(:deposit_build, category: "hand", setting: nil))
    create(:deposit_ore, ore: gold, deposit_build: create(:deposit_build, category: "ship"))

    assert_equal({gold.id => %w[ship hand]}, Ore.categories([gold.id]))
  end

  test "#current_deposit_ores leaves out rocks of other builds" do
    gold = create(:ore)
    current = create(:deposit_ore, ore: gold)
    create(:deposit_ore, ore: gold, deposit_build: create(:deposit_build, version: "0.0.1-old"))

    assert_equal [current], gold.current_deposit_ores.to_a
  end
end
