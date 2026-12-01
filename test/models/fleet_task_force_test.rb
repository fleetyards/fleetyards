# frozen_string_literal: true

require "test_helper"

class FleetTaskForceTest < ActiveSupport::TestCase
  setup do
    @fleet = create(:fleet)
    @system = create(:location, name: "Nyx", kind: "system")
    @station = create(:location, name: "Levski", kind: "station", system: @system, parent: @system)
  end

  test "a station names the system it is in as the home system" do
    task_force = create(:fleet_task_force, fleet: @fleet, home_location: @station)

    assert_equal @system, task_force.home_system
  end

  test "a system named as the home is its own home system" do
    task_force = create(:fleet_task_force, fleet: @fleet, home_location: @system)

    assert_equal @system, task_force.home_system
  end

  test "a station names the body it orbits the star with" do
    star = create(:location, name: "Nyx", kind: "star", system: @system, parent: @system)
    delamar = create(:location, name: "Delamar", kind: "moon", system: @system, parent: star)
    levski = create(:location, name: "Levski", kind: "station", system: @system, parent: delamar)

    assert_equal delamar, create(:fleet_task_force, fleet: @fleet, home_location: levski).home_body
    assert_equal delamar, create(:fleet_task_force, fleet: @fleet, home_location: delamar).home_body
    assert_nil create(:fleet_task_force, fleet: @fleet, home_location: star).home_body
    assert_nil create(:fleet_task_force, fleet: @fleet, home_location: @system).home_body
  end

  test "a Task Force need not be stationed anywhere" do
    assert_nil create(:fleet_task_force, fleet: @fleet).home_system
  end

  test "an id naming no place is refused rather than left to the foreign key" do
    task_force = build(:fleet_task_force, fleet: @fleet, home_location_id: SecureRandom.uuid)

    refute task_force.valid?
    assert_includes task_force.errors.details[:home_location], {error: :not_found}
  end

  test "names are unique in a fleet whatever their case" do
    create(:fleet_task_force, fleet: @fleet, name: "Levski Vanguard")

    refute build(:fleet_task_force, fleet: @fleet, name: "levski vanguard").valid?
    assert build(:fleet_task_force, name: "Levski Vanguard").valid?
  end

  test "a new Task Force goes to the end of the fleet's order" do
    first = create(:fleet_task_force, fleet: @fleet)
    second = create(:fleet_task_force, fleet: @fleet)

    assert_equal [first, second], @fleet.fleet_task_forces.reload.to_a
  end
end
