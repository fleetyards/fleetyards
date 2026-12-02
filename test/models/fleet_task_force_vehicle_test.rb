# frozen_string_literal: true

require "test_helper"

class FleetTaskForceVehicleTest < ActiveSupport::TestCase
  setup do
    @owner = create(:user)
    @officer = create(:user)
    @fleet = create(:fleet, officers: [@officer], members: [@owner])
    @task_force = create(:fleet_task_force, fleet: @fleet)
    @vehicle = create(:vehicle, user: @owner)
    FleetVehicle.find_or_create_by!(fleet: @fleet, vehicle: @vehicle)
  end

  test "a ship is stationed with one Task Force of a fleet at a time" do
    create(:fleet_task_force_vehicle, fleet_task_force: @task_force, vehicle: @vehicle)
    entry = build(:fleet_task_force_vehicle, fleet_task_force: create(:fleet_task_force, fleet: @fleet), vehicle: @vehicle)

    refute entry.valid?
    assert_includes entry.errors[:vehicle_id],
      I18n.t("activerecord.errors.models.fleet_task_force_vehicle.attributes.vehicle_id.already_stationed")
  end

  test "the same ship may serve a Task Force in each fleet its owner is in" do
    other_fleet = create(:fleet, members: [@owner])
    FleetVehicle.find_or_create_by!(fleet: other_fleet, vehicle: @vehicle)
    create(:fleet_task_force_vehicle, fleet_task_force: @task_force, vehicle: @vehicle)

    assert build(:fleet_task_force_vehicle, fleet_task_force: create(:fleet_task_force, fleet: other_fleet), vehicle: @vehicle).valid?
  end

  test "a ship the fleet cannot see is refused" do
    hidden = create(:vehicle, user: @owner)
    entry = build(:fleet_task_force_vehicle, fleet_task_force: @task_force, vehicle: hidden)

    refute entry.valid?
    assert_includes entry.errors.details[:vehicle], {error: :not_in_fleet}
  end

  test "a ship on a wishlist is refused" do
    wanted = create(:vehicle, user: @owner, wanted: true)
    FleetVehicle.find_or_create_by!(fleet: @fleet, vehicle: wanted)
    entry = build(:fleet_task_force_vehicle, fleet_task_force: @task_force, vehicle: wanted)

    refute entry.valid?
    assert_includes entry.errors.details[:vehicle], {error: :not_owned}
  end

  test "a loaner or a bundled snub is refused: it goes with its ship" do
    [{loaner: true}, {bundled: true}].each do |flags|
      snub = create(:vehicle, user: @owner)
      snub.update_columns(vehicle_id: @vehicle.id, **flags)
      FleetVehicle.find_or_create_by!(fleet: @fleet, vehicle: snub)
      entry = build(:fleet_task_force_vehicle, fleet_task_force: @task_force, vehicle: snub.reload)

      refute entry.valid?, flags.inspect
      assert_includes entry.errors.details[:vehicle], {error: :goes_with_parent}
    end
  end

  test "asking for a ship tells its owner, and accepting tells whoever asked" do
    entry = create(:fleet_task_force_vehicle, fleet_task_force: @task_force, vehicle: @vehicle, status: "requested",
      requested_by: @fleet.fleet_memberships.find_by!(user: @officer))

    assert Notification.exists?(user: @owner, notification_type: "fleet_task_force_ship_requested")

    entry.accept!

    assert entry.reload.accepted?
    assert_not_nil entry.accepted_at
    assert Notification.exists?(user: @officer, notification_type: "fleet_task_force_ship_accepted")
  end

  test "a ship the fleet stops seeing leaves its Task Force" do
    entry = create(:fleet_task_force_vehicle, fleet_task_force: @task_force, vehicle: @vehicle)

    FleetVehicle.find_by!(fleet: @fleet, vehicle: @vehicle).destroy

    refute FleetTaskForceVehicle.exists?(entry.id)
  end

  test "an owner leaving the fleet takes their ships out of its Task Forces" do
    entry = create(:fleet_task_force_vehicle, fleet_task_force: @task_force, vehicle: @vehicle)

    @fleet.fleet_memberships.find_by!(user: @owner).discard

    refute FleetTaskForceVehicle.exists?(entry.id)
  end

  test "a name the owner keeps private stays out of the officer's notification" do
    @vehicle.update!(name: "Secret Op Carrier", name_visible: false)
    entry = create(:fleet_task_force_vehicle, fleet_task_force: @task_force, vehicle: @vehicle, status: "requested",
      requested_by: @fleet.fleet_memberships.find_by!(user: @officer))

    entry.accept!

    title = Notification.find_by!(user: @officer, notification_type: "fleet_task_force_ship_accepted").title
    refute_includes title, "Secret Op Carrier"
    assert_includes title, @vehicle.model.name
  end

  test "an owner stationing their own ship tells nobody" do
    assert_no_difference -> { Notification.count } do
      create(:fleet_task_force_vehicle, fleet_task_force: @task_force, vehicle: @vehicle)
    end
  end
end
