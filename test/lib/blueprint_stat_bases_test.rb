# frozen_string_literal: true

require "test_helper"

class BlueprintStatBasesTest < ActiveSupport::TestCase
  test "reads a plain figure off a component's type data" do
    component = build(:component, type_data: {"max_health" => 3168.0})

    assert_in_delta 3168.0, BlueprintStatBases.new(component).for("gpp_shield_maxhealth")
  end

  # A weapon's damage is split across the types it deals, almost always with
  # one of them carrying the whole figure.
  test "sums a weapon's damage across the types it deals" do
    component = build(:component, type_data: {
      "damage_per_shot" => {"energy" => 350.0, "physical" => 25.0, "thermal" => 0.0}
    })

    assert_in_delta 375.0, BlueprintStatBases.new(component).for("gpp_weapon_damage")
  end

  # `type_data` is jsonb and enforces no shape, so a row need not hold the hash
  # the parser writes.
  test "says nothing when the damage figures are not a hash" do
    [[1, 2], 350.0, "350"].each do |shape|
      component = build(:component, type_data: {"damage_per_shot" => shape})

      assert_nil BlueprintStatBases.new(component).for("gpp_weapon_damage")
    end
  end

  test "reads a power plant's output for the pips crafting adds to it" do
    component = build(:component, type_data: {"power_base" => 28.0})

    assert_in_delta 28.0, BlueprintStatBases.new(component).for("gpp_itemresource_powergeneration")
  end

  test "reads a component's integrity off its durability" do
    component = build(:component, type_data: {"max_health" => 10.0}, durability: {"health" => 110.0})

    assert_in_delta 110.0, BlueprintStatBases.new(component).for("gpp_health_maxhealth")
  end

  test "says nothing for a stat the catalogue holds no figure for" do
    component = build(:component, type_data: {"max_health" => 10.0})

    assert_nil BlueprintStatBases.new(component).for("gpp_health_maxhealth")
    assert_nil BlueprintStatBases.new(component).for("gpp_weapon_recoil_kick")
  end

  test "reads a column off equipment" do
    equipment = create(:equipment, damage_reduction: 30)

    assert_in_delta 30.0, BlueprintStatBases.new(equipment).for("gpp_armor_damagemitigation")
  end

  # Armour states its band as one rendered string rather than as two columns.
  test "reads a weapon's best shot for a damage modifier" do
    equipment = create(:equipment, alpha_damage: 12)

    assert_in_delta 12.0, BlueprintStatBases.new(equipment).for("gpp_weapon_damage")
  end

  test "splits armour's temperature band into its two ends" do
    equipment = create(:equipment, temperature_rating: "-56 / 86 °C")
    bases = BlueprintStatBases.new(equipment)

    assert_in_delta(-56.0, bases.for("gpp_armor_temperaturemin"))
    assert_in_delta 86.0, bases.for("gpp_armor_temperaturemax")
  end

  # 15 of the 850 bands in the build omit the degree sign.
  test "splits a temperature band written without a degree sign" do
    equipment = create(:equipment, temperature_rating: "-61 / 91 C")

    assert_in_delta 91.0, BlueprintStatBases.new(equipment).for("gpp_armor_temperaturemax")
  end

  test "says nothing for a band it cannot read" do
    equipment = create(:equipment, temperature_rating: "chilly")

    assert_nil BlueprintStatBases.new(equipment).for("gpp_armor_temperaturemin")
  end

  # 5 of the 1,607 recipes make something no catalogue here carries.
  test "says nothing when the recipe makes nothing we hold" do
    assert_nil BlueprintStatBases.new(nil).for("gpp_shield_maxhealth")
  end
end
