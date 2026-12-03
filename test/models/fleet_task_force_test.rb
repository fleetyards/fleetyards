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

  def station(task_force, model: create(:model, :in_game), status: "accepted")
    member = create(:user)
    create(:fleet_membership, :accepted, fleet: @fleet, user: member)
    vehicle = create(:vehicle, user: member, model:)
    FleetVehicle.find_or_create_by!(fleet: @fleet, vehicle:)
    create(:fleet_task_force_vehicle, fleet_task_force: task_force, vehicle:, status:)
  end

  test "the lineup follows the ships stationed with it" do
    task_force = create(:fleet_task_force, fleet: @fleet)
    entry = station(task_force)
    requested = station(task_force, status: "requested")

    assert_equal [entry.vehicle_id], task_force.team.mission_ships.map(&:vehicle_id)

    requested.accept!
    assert_equal [entry.vehicle_id, requested.vehicle_id], task_force.team.mission_ships.reload.map(&:vehicle_id)

    entry.destroy!
    assert_equal [requested.vehicle_id], task_force.team.mission_ships.reload.map(&:vehicle_id)
  end

  test "a lineup ship gets a pilot seat nobody is listed for" do
    task_force = create(:fleet_task_force, fleet: @fleet)
    station(task_force)

    pilot = task_force.team.mission_ships.sole.mission_slots.sole

    assert_equal "pilot", pilot.role
    assert_empty pilot.mission_slot_candidates
  end

  test "a ship the game does not have yet stays out of the lineup" do
    task_force = create(:fleet_task_force, fleet: @fleet)
    station(task_force, model: create(:model))

    assert_empty task_force.team.mission_ships
  end

  test "a lineup built late picks up the ships already stationed" do
    task_force = create(:fleet_task_force, fleet: @fleet)
    entry = station(task_force)
    task_force.mission_team.destroy!

    assert_equal [entry.vehicle_id], task_force.reload.team.mission_ships.map(&:vehicle_id)
  end

  test "a lineup seat lists fleet members, not squadron rows" do
    task_force = create(:fleet_task_force, fleet: @fleet)
    station(task_force)
    pilot = task_force.team.mission_ships.sole.mission_slots.sole
    squadron = create(:fleet_squadron, fleet: @fleet)
    row = create(:fleet_squadron_membership, fleet_squadron: squadron, fleet_membership: @fleet.fleet_memberships.first)

    candidate = pilot.mission_slot_candidates.new(fleet_squadron_membership: row)

    refute candidate.valid?
    assert candidate.errors.added?(:fleet_squadron_membership, :task_force)
    assert pilot.mission_slot_candidates.new(fleet_member: row.fleet_membership).valid?
  end

  test "a stale lineup drops a ship deleted in bulk and follows a changed model" do
    task_force = create(:fleet_task_force, fleet: @fleet)
    gone = station(task_force)
    kept = station(task_force)
    Vehicle.delete_with_dependents([gone.vehicle_id])
    other = create(:model, :in_game)
    kept.vehicle.update_columns(model_id: other.id)

    assert task_force.reload.lineup_stale?

    task_force.sync_lineup!

    assert_equal [[kept.vehicle_id, other.id]], task_force.team.mission_ships.map { |ship| [ship.vehicle_id, ship.model_id] }
    refute task_force.lineup_stale?
  end
end
