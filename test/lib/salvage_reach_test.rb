# frozen_string_literal: true

require "test_helper"

class SalvageReachTest < ActiveSupport::TestCase
  VULTURE_ARM = {
    "salvage" => {
      "fracture" => {"min_radius" => 1.0, "max_radius" => 40.5, "time_per_metre" => 2.496},
      "disintegration" => {"max_radius" => 44.55, "time_per_metre" => 4.368}
    }
  }.freeze

  test "the hull radius is half the bounding-box diagonal" do
    model = build(:model, sc_length: 19.7, sc_beam: 17.4, sc_height: 5.1)

    assert_in_delta 13.39, SalvageReach.hull_radius(model), 0.01
  end

  test "the hull radius falls back to the curated dimensions" do
    model = build(:model, length: 3, beam: 4, height: 12, sc_length: nil)

    assert_in_delta 6.5, SalvageReach.hull_radius(model)
  end

  test "an unmeasured hull has no radius" do
    model = build(:model, length: 0, sc_length: nil)

    assert_nil SalvageReach.hull_radius(model)
  end

  test "a hull inside the disintegration field is ground down whole" do
    reach = salvager.reach(10)

    assert_equal "disintegrate", reach.action
    assert_in_delta 43.7, reach.seconds
  end

  # The Vulture fractures less than it disintegrates, so a hull between the two
  # is still ground down whole rather than reported out of reach.
  test "the larger field decides, whichever it is" do
    assert_equal "disintegrate", salvager.reach(42).action
  end

  test "a hull only the fracture field reaches is broken apart first" do
    figures = VULTURE_ARM["salvage"].merge("disintegration" => {"max_radius" => 18.0, "time_per_metre" => 3.64})
    reach = SalvageReach::Salvager.new(model: nil, **figures.transform_keys(&:to_sym)).reach(20)

    assert_equal "fracture", reach.action
    assert_in_delta 49.9, reach.seconds
  end

  test "a hull past both fields is out of reach" do
    reach = salvager.reach(50)

    assert_equal "out_of_reach", reach.action
    assert_nil reach.seconds
  end

  test "salvagers finds the ship whose arm carries structural figures" do
    vulture = create(:model, name: "Vulture")
    arm = create(:component, type_data: VULTURE_ARM)
    tool_hardpoint = create(:hardpoint, parent: vulture, source: :game_files)
    create(:hardpoint, parent: tool_hardpoint, source: :game_files, component: arm)
    create(:hardpoint, parent: create(:model), source: :game_files, component: create(:component, type_data: {}))

    found = SalvageReach.salvagers

    assert_equal [vulture], found.map(&:model)
    assert_in_delta 44.55, found.sole.max_radius
  end

  test "salvagers leaves out a hidden ship" do
    create(:hardpoint, parent: create(:model, hidden: true), source: :game_files, component: create(:component, type_data: VULTURE_ARM))

    assert_empty SalvageReach.salvagers
  end

  private def salvager
    SalvageReach::Salvager.new(model: nil, **VULTURE_ARM["salvage"].transform_keys(&:to_sym))
  end
end
