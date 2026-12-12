# frozen_string_literal: true

require "test_helper"

# `last_build` is preloaded for whole pages of rows, so it has to come back as
# one build per record rather than every build the environment retains.
class NewestBuildTest < ActiveSupport::TestCase
  CATALOGUES = {
    Blueprint => -> { create(:blueprint, :without_build) },
    Commodity => -> { create(:commodity, :without_build) },
    Component => -> { create(:component, :without_build) },
    Deposit => -> { create(:deposit) },
    Equipment => -> { create(:equipment, :without_build) },
    Faction => -> { create(:faction, with_build: false) },
    GameMission => -> { create(:game_mission, :without_build) },
    Location => -> { create(:location, :without_build) },
    Model => -> { create(:model) },
    Ore => -> { create(:ore, with_build: false) }
  }.freeze

  # What a build cannot be saved without, beyond its environment and version.
  BUILD_ATTRIBUTES = {
    Deposit => {category: "ship", setting: "surface"},
    Equipment => {name: "Rifle"},
    Commodity => {name: "Gold"}
  }.freeze

  CATALOGUES.each do |catalogue, make|
    test "#{catalogue.name}#last_build preloads only the newest build of each record" do
      record = instance_exec(&make)
      add_build(record, "0.0.1-live.1", at: 3.days.ago)
      newer = add_build(record, "0.0.2-live.1", at: 2.days.ago)
      other = instance_exec(&make)
      only = add_build(other, "0.0.1-live.1", at: 2.days.ago)

      rows = nil
      loaded = builds_loaded(newer.class) do
        rows = catalogue.where(id: [record.id, other.id]).includes(:last_build).index_by(&:id)
      end

      assert_equal newer, rows[record.id].last_build
      assert_equal only, rows[other.id].last_build
      assert_equal 2, loaded
    end
  end

  test "a newer build of another environment does not count" do
    component = create(:component, :without_build)
    live = add_build(component, "0.0.1-live.1", at: 2.days.ago)
    add_build(component, "0.0.2-ptu.1", at: 1.day.ago, environment: "ptu")

    assert_equal live, component.reload.last_build
  end

  test "builds that landed at the same moment are told apart by id" do
    component = create(:component, :without_build)
    at = 1.day.ago
    builds = [add_build(component, "0.0.1-live.1", at:), add_build(component, "0.0.2-live.1", at:)]

    assert_equal builds.max_by(&:id), component.reload.last_build
  end

  private def add_build(record, version, at:, environment: ScData::Source.environment)
    travel_to(at) { record.builds.create!(environment:, version:, **BUILD_ATTRIBUTES.fetch(record.class, {})) }
  end

  private def builds_loaded(build_class)
    count = 0
    counter = ->(*, payload) { count += payload[:record_count] if payload[:class_name] == build_class.name }

    ActiveSupport::Notifications.subscribed(counter, "instantiation.active_record") { yield }

    count
  end
end
