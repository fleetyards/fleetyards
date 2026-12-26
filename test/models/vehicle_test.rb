# frozen_string_literal: true

require "test_helper"

class VehicleTest < ActiveSupport::TestCase
  should belong_to(:user)
  should belong_to(:model)
  should belong_to(:picture).optional(true)
  should have_many(:model_paints).through(:vehicle_paints)
  should belong_to(:module_package).optional(true)
end

class VehicleBundledSnubCraftsTest < ActiveSupport::TestCase
  setup do
    @user = create(:user)
    @snub_model = create(:model)
    @parent_model = create(:model).tap { |m| m.snub_crafts << @snub_model }
  end

  test "a bundled child follows the way its parent was acquired" do
    parent = create(:vehicle, user: @user, model: @parent_model, bought_via: :reward_or_loot)
    bundled = Vehicle.find_by!(bundled: true, vehicle_id: parent.id)

    assert_predicate bundled, :bought_via_reward_or_loot?

    parent.update!(bought_via: :pledge_store)

    assert_predicate bundled.reload, :bought_via_pledge_store?
  end

  test "auto-creates a bundled child for each model.snub_crafts entry" do
    assert_difference -> { Vehicle.where(bundled: true, user_id: @user.id).count }, 1 do
      create(:vehicle, user: @user, model: @parent_model, wanted: false)
    end

    bundled = Vehicle.find_by(bundled: true, user_id: @user.id)
    assert_equal @snub_model.id, bundled.model_id
    assert_equal false, bundled.wanted
  end

  test "is idempotent: re-saving the parent does not duplicate the bundled child" do
    parent = create(:vehicle, user: @user, model: @parent_model, wanted: false)

    assert_no_difference -> { Vehicle.where(bundled: true, vehicle_id: parent.id).count } do
      parent.update!(name: "Renamed")
    end
  end

  test "cascades wanted state to the bundled child" do
    parent = create(:vehicle, user: @user, model: @parent_model, wanted: false)

    parent.update!(wanted: true)

    bundled = Vehicle.find_by(bundled: true, vehicle_id: parent.id)
    assert_equal true, bundled.wanted
  end

  test "destroys bundled children when the parent is destroyed" do
    parent = create(:vehicle, user: @user, model: @parent_model, wanted: false)
    assert_equal 1, Vehicle.where(bundled: true, vehicle_id: parent.id).count

    parent.destroy

    assert_equal 0, Vehicle.where(bundled: true, vehicle_id: parent.id).count
  end

  test "does not create bundled children for a loaner vehicle" do
    loaner_parent = create(:vehicle, :loaner, user: @user, model: @parent_model)

    assert_empty Vehicle.where(bundled: true, vehicle_id: loaner_parent.id)
  end

  test "does not recurse: bundled child does not create grand-bundled" do
    grand_snub = create(:model)
    @snub_model.snub_crafts << grand_snub

    create(:vehicle, user: @user, model: @parent_model, wanted: false)

    bundled_models = Vehicle.where(bundled: true, user_id: @user.id).pluck(:model_id)
    assert_equal [@snub_model.id], bundled_models
  end
end

class VehicleSnubCraftSwapsTest < ActiveSupport::TestCase
  setup do
    @user = create(:user)
    @stock = create(:model)
    @swapped_in = create(:model)
    @kept = create(:model)
    @parent_model = create(:model).tap { |m| m.snub_crafts << [@stock, @kept] }
  end

  test "a ship whose pledge came with another snub craft bundles that one instead" do
    parent = create(:vehicle, user: @user, model: @parent_model, snub_craft_swaps: {@stock.id => @swapped_in.id})

    assert_equal [@kept.id, @swapped_in.id].sort, bundled_model_ids(parent).sort
  end

  test "a swap read later replaces the snub craft the ship already bundled" do
    parent = create(:vehicle, user: @user, model: @parent_model)
    assert_equal [@kept.id, @stock.id].sort, bundled_model_ids(parent).sort

    parent.update!(snub_craft_swaps: {@stock.id => @swapped_in.id})

    assert_equal [@kept.id, @swapped_in.id].sort, bundled_model_ids(parent).sort
  end

  test "a swap read later keeps what the owner set on the bundled craft" do
    parent = create(:vehicle, user: @user, model: @parent_model)
    bundled = Vehicle.find_by!(bundled: true, vehicle_id: parent.id, model_id: @stock.id)
    bundled.update!(name: "Scout")

    parent.update!(snub_craft_swaps: {@stock.id => @swapped_in.id})

    assert_equal [@swapped_in.id, "Scout"], [bundled.reload.model_id, bundled.name]
  end

  test "a swap read while bundled craft are not added still swaps the one the ship has" do
    parent = create(:vehicle, user: @user, model: @parent_model)

    Vehicle.with_bundled_snub_crafts(false) do
      parent.update!(snub_craft_swaps: {@stock.id => @swapped_in.id})
    end

    assert_equal [@kept.id, @swapped_in.id].sort, bundled_model_ids(parent).sort
  end

  test "a swap dropped later brings the model's snub craft back" do
    parent = create(:vehicle, user: @user, model: @parent_model, snub_craft_swaps: {@stock.id => @swapped_in.id})

    parent.update!(snub_craft_swaps: nil)

    assert_equal [@kept.id, @stock.id].sort, bundled_model_ids(parent).sort
  end

  private def bundled_model_ids(parent)
    Vehicle.where(bundled: true, vehicle_id: parent.id).pluck(:model_id)
  end
end

class VehicleLoanersTest < ActiveSupport::TestCase
  setup do
    @user = create(:user)
    @loaner_model = create(:model)
    @parent_model = create(:model).tap { |m| m.loaners << @loaner_model }
  end

  test "auto-creates a loaner for each model.loaners entry" do
    assert_difference -> { Vehicle.where(loaner: true, user_id: @user.id).count }, 1 do
      create(:vehicle, user: @user, model: @parent_model, wanted: false)
    end

    loaner = Vehicle.find_by(loaner: true, user_id: @user.id)
    assert_equal @loaner_model.id, loaner.model_id
    assert_equal false, loaner.wanted
  end

  test "is idempotent: re-saving the parent does not duplicate the loaner" do
    parent = create(:vehicle, user: @user, model: @parent_model, wanted: false)

    assert_no_difference -> { Vehicle.where(loaner: true, vehicle_id: parent.id).count } do
      parent.update!(name: "Renamed")
    end
  end

  test "cascades wanted state to the loaner" do
    parent = create(:vehicle, user: @user, model: @parent_model, wanted: false)

    parent.update!(wanted: true)

    loaners = Vehicle.where(loaner: true, vehicle_id: parent.id)
    assert_equal 1, loaners.count
    assert_equal true, loaners.first.wanted
  end

  # The lookup used to be scoped by `wanted`, so a flip missed the existing row,
  # created a second one and stranded the first with the old value -- which is
  # what put loaners of wishlisted ships into fleets.
  test "flipping wanted back and forth strands no loaner" do
    parent = create(:vehicle, user: @user, model: @parent_model, wanted: false)

    parent.update!(wanted: true)
    parent.update!(wanted: false)

    loaners = Vehicle.where(loaner: true, vehicle_id: parent.id)
    assert_equal 1, loaners.count
    assert_equal false, loaners.first.wanted
  end

  # The `hidden` recomputation matched the row it was about, so a visible loaner
  # answered "yes, a visible loaner exists" about itself and hid itself on the
  # parent's next save.
  test "re-saving the parent does not hide its only loaner" do
    parent = create(:vehicle, user: @user, model: @parent_model, wanted: false)
    assert_equal false, Vehicle.find_by(loaner: true, vehicle_id: parent.id).hidden

    parent.update!(name: "Renamed")

    assert_equal false, Vehicle.find_by(loaner: true, vehicle_id: parent.id).hidden
  end

  test "keeps exactly one visible loaner when two parents loan the same model" do
    other_parent_model = create(:model).tap { |m| m.loaners << @loaner_model }

    create(:vehicle, user: @user, model: @parent_model, wanted: false)
    create(:vehicle, user: @user, model: other_parent_model, wanted: false)

    loaners = Vehicle.where(loaner: true, user_id: @user.id, model_id: @loaner_model.id)
    assert_equal 2, loaners.count
    assert_equal 1, loaners.where(hidden: false).count
  end

  # The old wanted-scoped lookup left parents holding several rows per loaner
  # model; updating only one of them stranded the others on the next flip.
  test "a flip collapses duplicate loaners to one, in step with the parent" do
    parent = create(:vehicle, user: @user, model: @parent_model, wanted: false)
    Vehicle.find_by(loaner: true, vehicle_id: parent.id).dup.tap { |row| row.rank = nil }.save!

    parent.update!(wanted: true)

    loaners = Vehicle.where(loaner: true, vehicle_id: parent.id)
    assert_equal 1, loaners.count
    assert_equal true, loaners.first.wanted
  end

  # A parent's duplicates can sit in both wanted groups, each visible there.
  # Collapsing them must not leave another parent's loaner hidden in the group
  # that just lost its visible row.
  test "collapsing duplicates hands a group's visibility to another parent's loaner" do
    other_parent_model = create(:model).tap { |m| m.loaners << @loaner_model }
    first = create(:vehicle, user: @user, model: @parent_model, wanted: false)
    Vehicle.find_by(loaner: true, vehicle_id: first.id).dup
      .tap { |row| row.assign_attributes(wanted: true, hidden: false, rank: nil) }.save!
    second = create(:vehicle, user: @user, model: other_parent_model, wanted: true)
    second_loaner = Vehicle.find_by(loaner: true, vehicle_id: second.id)
    assert_equal true, second_loaner.hidden

    first.reload.update!(name: "Renamed")

    assert_equal 1, Vehicle.where(loaner: true, vehicle_id: first.id).count
    assert_equal false, second_loaner.reload.hidden
  end

  test "saving the parent removes a loaner its model no longer lends" do
    parent = create(:vehicle, user: @user, model: @parent_model, wanted: false)
    ModelLoaner.where(model: @parent_model, loaner_model: @loaner_model).delete_all

    parent.reload.update!(name: "Renamed")

    assert_empty Vehicle.where(loaner: true, vehicle_id: parent.id)
  end

  test "destroying a parent hands visibility to another parent's loaner of the same model" do
    other_parent_model = create(:model).tap { |m| m.loaners << @loaner_model }
    first = create(:vehicle, user: @user, model: @parent_model, wanted: false)
    second = create(:vehicle, user: @user, model: other_parent_model, wanted: false)
    assert_equal false, Vehicle.find_by(loaner: true, vehicle_id: first.id).hidden

    first.destroy

    assert_equal false, Vehicle.find_by(loaner: true, vehicle_id: second.id).hidden
  end

  test "destroys loaners when the parent is destroyed" do
    parent = create(:vehicle, user: @user, model: @parent_model, wanted: false)
    assert_equal 1, Vehicle.where(loaner: true, vehicle_id: parent.id).count

    parent.destroy

    assert_equal 0, Vehicle.where(loaner: true, vehicle_id: parent.id).count
  end

  test "does not create loaners for a loaner vehicle" do
    loaner_parent = create(:vehicle, :loaner, user: @user, model: @parent_model)

    assert_empty Vehicle.where(loaner: true, vehicle_id: loaner_parent.id)
  end
end

class VehicleOutOfSyncLoanerParentIdsTest < ActiveSupport::TestCase
  setup do
    @user = create(:user)
    @loaner_model = create(:model)
    @parent_model = create(:model).tap { |m| m.loaners << @loaner_model }
    @parent = create(:vehicle, user: @user, model: @parent_model, wanted: false)
    @loaner = Vehicle.find_by!(loaner: true, vehicle_id: @parent.id)
  end

  def out_of_sync
    Vehicle.out_of_sync_loaner_parent_ids([@parent_model.id])
  end

  test "leaves out a parent whose loaners are in sync" do
    assert_empty out_of_sync
  end

  test "names a parent missing a listed loaner" do
    @loaner.delete

    assert_equal [@parent.id], out_of_sync
  end

  test "names a parent holding a loaner its model no longer lists" do
    ModelLoaner.where(model: @parent_model).update_all(hidden: true)

    assert_equal [@parent.id], out_of_sync
  end

  test "names a parent holding two loaners of one model" do
    create(:vehicle, :loaner, user: @user, model: @loaner_model, vehicle_id: @parent.id, hidden: true)

    assert_equal [@parent.id], out_of_sync
  end

  test "names a parent whose loaner disagrees on wanted" do
    @loaner.update_columns(wanted: true)

    assert_equal [@parent.id], out_of_sync
  end

  test "names a parent whose loaner group has no visible row" do
    @loaner.update_columns(hidden: true)

    assert_equal [@parent.id], out_of_sync
  end

  test "names both parents of a loaner group with two visible rows" do
    second = create(:vehicle, user: @user, model: @parent_model, wanted: false)
    Vehicle.where(loaner: true, vehicle_id: second.id).update_all(hidden: false)

    assert_equal [@parent.id, second.id].sort, out_of_sync.sort
  end
end

class VehicleHiddenByUserTest < ActiveSupport::TestCase
  setup do
    @user = create(:user)
    @loaner_model = create(:model)
    @snub_model = create(:model)
    @parent_model = create(:model).tap do |model|
      model.loaners << @loaner_model
      model.snub_crafts << @snub_model
    end
  end

  test "a hidden ship drops out of every visible and public listing" do
    vehicle = create(:vehicle, user: @user, model: @parent_model, wanted: false, public: true)

    vehicle.update!(hidden_by_user: true)

    assert_not_includes Vehicle.visible, vehicle
    assert_not_includes Vehicle.public, vehicle
    assert_equal true, vehicle.reload.public
  end

  test "its loaner and bundled snub craft are hidden with it" do
    parent = create(:vehicle, user: @user, model: @parent_model, wanted: false)

    parent.update!(hidden_by_user: true)

    children = Vehicle.where(vehicle_id: parent.id)
    assert_equal 2, children.count
    assert children.all?(&:hidden_by_user)
    assert_empty Vehicle.visible.where(vehicle_id: parent.id)
  end

  test "hiding the parent of a group's visible loaner hands visibility to another parent's loaner" do
    other_parent_model = create(:model).tap { |m| m.loaners << @loaner_model }
    first = create(:vehicle, user: @user, model: @parent_model, wanted: false)
    second = create(:vehicle, user: @user, model: other_parent_model, wanted: false)
    assert_equal false, Vehicle.find_by(loaner: true, vehicle_id: first.id).hidden

    first.update!(hidden_by_user: true)

    visible = Vehicle.visible.where(loaner: true, user_id: @user.id, model_id: @loaner_model.id)
    assert_equal [second.id], visible.map(&:vehicle_id)
  end

  test "unhiding keeps exactly one visible loaner of the model" do
    other_parent_model = create(:model).tap { |m| m.loaners << @loaner_model }
    first = create(:vehicle, user: @user, model: @parent_model, wanted: false)
    create(:vehicle, user: @user, model: other_parent_model, wanted: false)
    first.update!(hidden_by_user: true)

    first.update!(hidden_by_user: false)

    loaners = Vehicle.where(loaner: true, user_id: @user.id, model_id: @loaner_model.id)
    assert_equal 2, loaners.count
    assert_equal 1, loaners.visible.count
  end

  test "moving a hidden ship to the wishlist unhides it" do
    vehicle = create(:vehicle, user: @user, model: @parent_model, wanted: false)
    vehicle.update!(hidden_by_user: true)

    vehicle.update!(wanted: true)

    assert_equal false, vehicle.reload.hidden_by_user
    assert_empty Vehicle.where(vehicle_id: vehicle.id, hidden_by_user: true)
  end

  test "names a parent whose loaner disagrees on hidden_by_user" do
    parent = create(:vehicle, user: @user, model: @parent_model, wanted: false)
    Vehicle.where(loaner: true, vehicle_id: parent.id).update_all(hidden_by_user: true)

    assert_equal [parent.id], Vehicle.out_of_sync_loaner_parent_ids([@parent_model.id])
  end

  test "a hidden ship and its loaner leave the fleet" do
    membership = create(:fleet_membership, :accepted, user: @user)
    parent = create(:vehicle, user: @user, model: @parent_model, wanted: false)
    Sidekiq::Testing.inline! { parent.update_fleet_vehicle }
    loaner = Vehicle.find_by!(loaner: true, vehicle_id: parent.id)
    membership.update_fleet_vehicle(loaner)
    assert_equal 2, FleetVehicle.where(fleet_id: membership.fleet_id).count

    Sidekiq::Testing.inline! { parent.update!(hidden_by_user: true) }

    assert_empty FleetVehicle.where(fleet_id: membership.fleet_id)
  end
end

class VehicleScheduleFleetVehicleUpdateTest < ActiveSupport::TestCase
  setup do
    @vehicle = create(:vehicle)
    Sidekiq::Worker.clear_all
  end

  test "enqueues update job on purchase change" do
    @vehicle.update!(wanted: !@vehicle.wanted)
    assert_operator Updater::FleetVehicleUpdateJob.jobs.size, :>=, 1
  end

  test "does not enqueue update job if vehicle is hidden" do
    @vehicle.update!(hidden: true)
    Sidekiq::Worker.clear_all

    @vehicle.update!(wanted: !@vehicle.wanted)

    assert_equal 0, Updater::FleetVehicleUpdateJob.jobs.size
  end
end

# Nothing a user did to their own ship was recorded: the old guard needed an
# `author_id`, which is an `attr_accessor` only an admin action sets. Recording
# the owner's edits means the machine writes have to be held out by something
# else, and these are the paths that would otherwise bury them.
class VehicleVersioningTest < ActiveSupport::TestCase
  def versions_for(vehicle)
    PaperTrail::Version.where(item_type: "Vehicle", item_id: vehicle.id)
  end

  test "a rename records a version carrying the change" do
    vehicle = create(:vehicle)

    assert_difference -> { versions_for(vehicle).count }, 1 do
      vehicle.update!(name: "Renamed by its owner")
    end

    assert_equal [nil, "Renamed by its owner"],
      versions_for(vehicle).order(created_at: :desc).first.changeset["name"]
  end

  test "picking a paint picture records a version" do
    vehicle = create(:vehicle)
    paint = create(:model_paint, :with_store_image, model: vehicle.model)

    assert_difference -> { versions_for(vehicle).count }, 1 do
      vehicle.update!(picture: paint)
    end

    assert_equal paint.id,
      versions_for(vehicle).order(created_at: :desc).first.changeset["picture_id"].last
  end

  test "a retrofit records a version" do
    vehicle = create(:vehicle)
    other_model = create(:model)

    assert_difference -> { versions_for(vehicle).count }, 1 do
      vehicle.update!(model_id: other_model.id)
    end
  end

  test "adding a ship records its first version" do
    vehicle = create(:vehicle)

    assert_equal ["create"], versions_for(vehicle).pluck(:event)
  end

  test "a loaner records nothing of its own" do
    user = create(:user)
    loaner_model = create(:model)
    parent_model = create(:model).tap { |model| model.loaners << loaner_model }

    parent = create(:vehicle, user:, model: parent_model, wanted: false)
    loaner = Vehicle.find_by!(loaner: true, vehicle_id: parent.id)

    assert_empty versions_for(loaner)

    # The parent save recomputes the loaner's `wanted`, which is in `only:`.
    assert_no_difference -> { versions_for(loaner).count } do
      parent.update!(wanted: true)
    end
  end

  test "a bundled snub craft records nothing of its own" do
    user = create(:user)
    snub_model = create(:model)
    parent_model = create(:model).tap { |model| model.snub_crafts << snub_model }

    parent = create(:vehicle, user:, model: parent_model, wanted: false)
    bundled = Vehicle.find_by!(bundled: true, vehicle_id: parent.id)

    assert_empty versions_for(bundled)

    assert_no_difference -> { versions_for(bundled).count } do
      parent.update!(wanted: true)
    end
  end

  test "a write inside a disabled block records nothing" do
    vehicle = create(:vehicle)

    assert_no_difference -> { versions_for(vehicle).count } do
      PaperTrail.request(enabled: false) do
        vehicle.update!(name: "Renamed by a sync")
      end
    end
  end

  test "update_columns records nothing" do
    vehicle = create(:vehicle)

    assert_no_difference -> { versions_for(vehicle).count } do
      vehicle.update_columns(wanted: true, updated_at: Time.zone.now)
    end
  end

  test "a destroyed ship keeps no versions" do
    vehicle = create(:vehicle)
    vehicle.update!(name: "Renamed by its owner")

    vehicle.destroy!

    assert_empty versions_for(vehicle)
  end

  # Modules and upgrades are destroyed and recreated wholesale on every PATCH
  # that names them, so versioning them would record churn, not change.
  test "a module change records nothing" do
    vehicle = create(:vehicle)
    model_module = create(:model_module)

    assert_no_difference -> { PaperTrail::Version.where(item_type: "VehicleModule").count } do
      vehicle.vehicle_modules.create!(model_module:)
    end
  end
end

class VehicleDeleteWithDependentsTest < ActiveSupport::TestCase
  setup do
    @user = create(:user)
  end

  test "takes the rows hanging off the vehicle and leaves the loadout it flew" do
    vehicle = create(:vehicle, user: @user)
    vehicle.model.update!(production_status: "flight-ready")
    loadout = create(:vehicle_loadout, :active, vehicle: vehicle)
    TaskForce.create!(vehicle: vehicle, hangar_group: create(:hangar_group, user: @user))
    FleetVehicle.create!(fleet: create(:fleet), vehicle: vehicle)

    Vehicle.delete_with_dependents([vehicle.id])

    assert_empty Vehicle.where(id: vehicle.id)
    assert VehicleLoadout.exists?(loadout.id)
    assert_empty TaskForce.where(vehicle_id: vehicle.id)
    assert_empty FleetVehicle.where(vehicle_id: vehicle.id)
    assert_empty PaperTrail::Version.where(item_type: "Vehicle", item_id: vehicle.id)
  end

  # The constraint behind that list: the tables it has to remember are the two
  # with no foreign key, so a delete going around this method used to strand
  # them silently.
  test "the database takes the join rows of a vehicle deleted around this method" do
    vehicle = create(:vehicle, user: @user)
    TaskForce.create!(vehicle: vehicle, hangar_group: create(:hangar_group, user: @user))
    FleetVehicle.create!(fleet: create(:fleet), vehicle: vehicle)

    Vehicle.where(id: vehicle.id).delete_all

    assert_empty TaskForce.where(vehicle_id: vehicle.id)
    assert_empty FleetVehicle.where(vehicle_id: vehicle.id)
  end

  test "takes the loaners and bundled snub crafts of the vehicles it deletes" do
    loaner_model = create(:model)
    snub_craft_model = create(:model)
    parent_model = create(:model).tap do |model|
      model.loaners << loaner_model
      model.snub_crafts << snub_craft_model
    end
    parent = create(:vehicle, user: @user, model: parent_model)

    assert_equal 2, Vehicle.where(vehicle_id: parent.id).count

    Vehicle.delete_with_dependents([parent.id])

    assert_empty Vehicle.where(vehicle_id: parent.id)
  end

  test "leaves a visible loaner behind when the visible one is deleted" do
    loaner_model = create(:model)
    parent_model = create(:model).tap { |model| model.loaners << loaner_model }
    other_parent_model = create(:model).tap { |model| model.loaners << loaner_model }
    create(:vehicle, user: @user, model: parent_model)
    create(:vehicle, user: @user, model: other_parent_model)

    visible = Vehicle.find_by(loaner: true, user_id: @user.id, model_id: loaner_model.id, hidden: false)

    Sidekiq::Worker.clear_all

    Vehicle.delete_with_dependents([visible.parent_vehicle.id])

    remaining = Vehicle.where(loaner: true, user_id: @user.id, model_id: loaner_model.id)
    assert_equal 1, remaining.count
    assert_equal 1, remaining.where(hidden: false).count

    # Queued from `after_all_transactions_commit`, so a worker cannot read the
    # hangar as it was before the delete.
    assert_equal [remaining.first.id], Updater::FleetVehicleUpdateJob.jobs.map { |job| job["args"].first }
  end

  test "detaches a ship inventory under a name no sibling holds" do
    model = create(:model)
    first = create(:vehicle, user: @user, model: model)
    second = create(:vehicle, user: @user, model: model)
    Inventory.provision_for(first, holder: @user)
    Inventory.provision_for(second, holder: @user)

    Vehicle.delete_with_dependents([first.id, second.id])

    inventories = Inventory.where(holder: @user)
    assert_equal 2, inventories.count
    assert_equal 2, inventories.pluck(:name).uniq.size
    assert_equal 2, inventories.pluck(:slug).uniq.size
    assert_equal [model.name, model.name], inventories.pluck(:location)
    assert_equal [nil, nil], inventories.pluck(:vehicle_id)
  end

  # An inventory left invalid by something else entirely must not be what stops
  # somebody deleting a ship, and the label still has to land.
  test "detaches an inventory that no longer validates" do
    vehicle = create(:vehicle, user: @user)
    inventory = Inventory.provision_for(vehicle, holder: @user)
    inventory.update_column(:name, "")
    assert_not inventory.reload.valid?

    Vehicle.find(vehicle.id).destroy!

    assert_nil Vehicle.find_by(id: vehicle.id)
    assert_equal vehicle.display_name, inventory.reload.location
  end

  # What keeps two inventories detaching at once from choosing the same suffix:
  # the read is locked, and ordered so neither waits on a row the other holds.
  test "claims the name under a lock taken in a fixed order" do
    vehicle = create(:vehicle, user: @user)
    Inventory.provision_for(vehicle, holder: @user)

    claim = statements_for { Vehicle.find(vehicle.id).destroy! }
      .find { |sql| sql.include?("inventories") && sql.include?("FOR UPDATE") }

    assert claim, "the name claim takes no lock"
    assert_includes claim, %(ORDER BY "inventories"."id")
  end

  test "detaches a ship inventory on a single destroy too" do
    model = create(:model)
    first = create(:vehicle, user: @user, model: model)
    second = create(:vehicle, user: @user, model: model)
    Inventory.provision_for(first, holder: @user)
    Inventory.provision_for(second, holder: @user)

    Vehicle.find(first.id).destroy!
    Vehicle.find(second.id).destroy!

    assert_equal 2, Inventory.where(holder: @user).pluck(:name).uniq.size
  end

  test "records a ship the pledge store never sells as bought in game" do
    vehicle = create(:vehicle, user: @user, model: create(:model, ingame_only: true))

    assert vehicle.bought_via_ingame?
  end

  test "refuses to move such an entry back to the pledge store" do
    vehicle = create(:vehicle, user: @user, model: create(:model, ingame_only: true))

    vehicle.update!(bought_via: :pledge_store)

    assert vehicle.reload.bought_via_ingame?
  end

  test "keeps an in-game-only ship that came from a reward or loot" do
    vehicle = create(:vehicle, user: @user, model: create(:model, ingame_only: true), bought_via: :reward_or_loot)

    vehicle.update!(flagship: true)

    assert vehicle.reload.bought_via_reward_or_loot?
  end

  test "corrects an in-game-only ship that holds no source at all" do
    vehicle = create(:vehicle, user: @user, model: create(:model, ingame_only: true))
    vehicle.update_columns(bought_via: nil)

    vehicle.reload.update!(flagship: true)

    assert vehicle.reload.bought_via_ingame?
  end

  test ".acquired_in_game leaves out what came from the pledge store" do
    bought = create(:vehicle, user: @user, bought_via: :ingame)
    looted = create(:vehicle, user: @user, bought_via: :reward_or_loot)
    create(:vehicle, user: @user, bought_via: :pledge_store)

    assert_equal [bought.id, looted.id].sort, Vehicle.acquired_in_game.pluck(:id).sort
  end

  test "leaves a pledge ship on the way it says it was bought" do
    vehicle = create(:vehicle, user: @user, model: create(:model), bought_via: :pledge_store)

    assert vehicle.bought_via_pledge_store?
  end

  private def statements_for
    statements = []
    subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") do |*, payload|
      statements << payload[:sql] unless payload[:name] == "SCHEMA"
    end

    yield
    statements
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber)
  end
end

class VehicleRankTest < ActiveSupport::TestCase
  setup do
    @user = create(:user)
  end

  test "a new vehicle is ranked after the owner's others" do
    first = create(:vehicle, user: @user)
    second = create(:vehicle, user: @user)
    third = create(:vehicle, user: @user)

    assert_equal [first, second, third], @user.vehicles.ranked.to_a
  end

  test "ranks are grouped per owner" do
    create(:vehicle, user: @user)
    other = create(:vehicle, user: create(:user))

    assert_equal "U", other.rank
  end

  test "a rank handed in is kept" do
    create(:vehicle, user: @user)
    vehicle = create(:vehicle, user: @user, rank: "0U")

    assert_equal "0U", vehicle.rank
    assert_equal vehicle, @user.vehicles.ranked.first
  end

  test "ranks sort by byte, not by the database collation" do
    upper = create(:vehicle, user: @user, rank: "B")
    lower = create(:vehicle, user: @user, rank: "a")

    assert_equal [upper, lower], @user.vehicles.ranked.to_a
  end

  test "a move between ranks that diverge early lands between them" do
    taken = create(:vehicle, user: @user, rank: "7F")
    before = create(:vehicle, user: @user, rank: "7S")
    after = create(:vehicle, user: @user, rank: "89tg")
    moved = create(:vehicle, user: @user, rank: "a")

    moved.move_next_to!(before, after: true)

    assert_equal [taken, before, moved, after], @user.vehicles.ranked.to_a
  end
end

class LexorankValueBetweenTest < ActiveSupport::TestCase
  # `mid` answers any character between two others, so ranks pick up uppercase
  # letters and punctuation as well as the base-36 ones they start with.
  ALPHABET = ("0".ord.."z".ord).map(&:chr).freeze

  test "every rank lands strictly between its neighbours" do
    ranking = Vehicle.lexorank_ranking
    seed = Random.new_seed
    random = Random.new(seed)

    5000.times do
      before, after = Array.new(2) { Array.new(random.rand(1..5)) { ALPHABET.sample(random:) }.join }.sort
      before = nil if random.rand(10).zero?
      after = nil if random.rand(10).zero?
      # Nothing may start with "z", and nothing sorts below "0".
      next if before == after || [before, after].any? { |rank| rank&.start_with?("z") } || after&.match?(/\A0+\z/)

      message = "between #{before.inspect} and #{after.inspect} (seed #{seed})"
      # Nothing sorts between "3" and "30": the next character would have to be
      # below "0".
      if before && after&.match?(/\A#{Regexp.escape(before)}0+\z/)
        assert_raises(Lexorank::InvalidRankError, message) { ranking.value_between(before, after) }
        next
      end

      rank = ranking.value_between(before, after)

      assert_operator rank, :>, before, message if before
      assert_operator rank, :<, after, message if after
    end
  end

  test "an open end is bounded by the other neighbour alone" do
    ranking = Vehicle.lexorank_ranking

    assert_operator ranking.value_between("yyyy", nil), :>, "yyyy"
    assert_operator ranking.value_between(nil, "02"), :<, "02"
  end

  test "finds a vehicle by its id" do
    vehicle = create(:vehicle)

    assert_equal vehicle, vehicle.user.vehicles.find_by_id_or_serial!(vehicle.id)
  end

  test "finds a vehicle by its serial, in any case" do
    vehicle = create(:vehicle, serial: "IC-0210-AB")

    assert_equal vehicle, vehicle.user.vehicles.find_by_id_or_serial!("ic-0210-ab")
  end

  test "finds a vehicle whose serial looks like an id" do
    serial = SecureRandom.uuid.upcase
    vehicle = create(:vehicle)
    vehicle.update_column(:serial, serial)

    assert_equal vehicle, vehicle.user.vehicles.find_by_id_or_serial!(serial.downcase)
  end

  test "raises for a vehicle outside the scope" do
    vehicle = create(:vehicle)

    assert_raises(ActiveRecord::RecordNotFound) do
      create(:user).vehicles.find_by_id_or_serial!(vehicle.id)
    end
  end

  test "normalises a serial into the game's format" do
    assert_equal "L8-4261-HA", create(:vehicle, serial: " l8-4261-ha ").serial
    assert_equal "L8-4261-HA", create(:vehicle, serial: "l84261ha").serial
    assert_equal "L8-4261-HA", create(:vehicle, serial: "L8 4261 HA").serial
  end

  test "rejects a serial outside the game's format" do
    vehicle = build(:vehicle, serial: "SUB FLAGSHIP")

    assert_not vehicle.valid?
    assert vehicle.errors.added?(:serial, :serial_format)
  end

  test "keeps a serial from before the format when other fields change" do
    vehicle = create(:vehicle)
    vehicle.update_column(:serial, "LTI   ")

    assert vehicle.update(name: "Renamed")
    assert_equal "LTI   ", vehicle.reload.serial
  end

  test "rejects a serial from before the format once it is edited" do
    vehicle = create(:vehicle)
    vehicle.update_column(:serial, "LTI")

    assert_not vehicle.update(serial: "LTI2")
  end
end

class VehicleModelImageTest < ActiveSupport::TestCase
  test "drops a gallery picture of the old model when the model changes" do
    vehicle = create(:vehicle)
    vehicle.update!(picture: create(:image, gallery: vehicle.model))

    vehicle.update!(model: create(:model))

    assert_nil vehicle.reload.picture_id
  end

  test "keeps saving once its picked gallery picture is disabled" do
    vehicle = create(:vehicle)
    image = create(:image, gallery: vehicle.model)
    vehicle.update!(picture: image)
    image.update!(enabled: false)

    assert vehicle.reload.update(name: "Starfall")
  end

  test "stores a blank dedication plaque line as nil" do
    vehicle = create(:vehicle, dedication: " ", affiliation: "", operations_group: "", launch_port: "")

    assert_nil vehicle.dedication
    assert_nil vehicle.affiliation
    assert_nil vehicle.operations_group
    assert_nil vehicle.launch_port
  end

  test "keeps a dedication to a line or two" do
    assert build(:vehicle, dedication: "a" * Vehicle::DEDICATION_LIMIT).valid?
    assert_not build(:vehicle, dedication: "a" * (Vehicle::DEDICATION_LIMIT + 1)).valid?
  end

  test "trims the blank lines around a dedication verse" do
    vehicle = create(:vehicle, dedication: "To boldly go", dedication_verse: "\nFair winds,\nand following seas.\n\n")

    assert_equal "Fair winds,\nand following seas.", vehicle.dedication_verse
    assert_nil create(:vehicle, dedication: "To boldly go", dedication_verse: " \n ").dedication_verse
  end

  test "keeps a dedication verse to #{Vehicle::DEDICATION_VERSE_LIMIT} characters" do
    assert build(:vehicle, dedication_verse: "a" * Vehicle::DEDICATION_VERSE_LIMIT).valid?
    assert_not build(:vehicle, dedication_verse: "a" * (Vehicle::DEDICATION_VERSE_LIMIT + 1)).valid?
  end

  test "drops the dedication verse with the dedication" do
    vehicle = create(:vehicle, dedication: "To boldly go", dedication_verse: "Fair winds")
    vehicle.update!(dedication: nil)

    assert_nil vehicle.reload.dedication_verse
  end

  test "keeps a supporter style when only the dedication verse changes" do
    vehicle = create(:vehicle, dedication: "To boldly go")
    vehicle.update_column(:plaque_style, "carbon")
    vehicle.update!(dedication_verse: "Fair winds")

    assert_equal "carbon", vehicle.reload.plaque_style
  end

  test "accepts only the lore's operations groups" do
    assert build(:vehicle, operations_group: "nine_tails").valid?
    assert_not build(:vehicle, operations_group: "vanduul_clan").valid?
  end

  test "names the launch port after the location it links" do
    port = create(:location, name: "Port Olisar")
    vehicle = create(:vehicle, launch_port_location: port)

    assert_equal "Port Olisar", vehicle.launch_port
  end

  test "keeps a supporter style on the plaque after the support ends" do
    vehicle = create(:vehicle, dedication: "To boldly go")
    vehicle.update_column(:plaque_style, "carbon")

    assert_equal "carbon", vehicle.effective_plaque_style
  end

  test "drops a supporter style once a non-supporter edits the plaque" do
    vehicle = create(:vehicle, dedication: "To boldly go")
    vehicle.update_column(:plaque_style, "carbon")

    vehicle.update!(name: "Contorta")
    assert_equal "carbon", vehicle.reload.plaque_style

    vehicle.update!(affiliation: "Maru Inc.")
    assert_equal "brass", vehicle.reload.plaque_style
  end

  test "keeps a supporter's style through an edit of the plaque" do
    vehicle = create(:vehicle, dedication: "To boldly go")
    vehicle.update_column(:plaque_style, "carbon")
    create(:supporter_contribution, user: vehicle.user)

    Vehicle.find(vehicle.id).update!(dedication: "Ad astra")
    assert_equal "carbon", vehicle.reload.plaque_style
  end

  test "accepts only the known plaque styles" do
    assert build(:vehicle, plaque_style: "manufacturer").valid?
    assert_not build(:vehicle, plaque_style: "chrome").valid?
  end

  test "keeps the plaque picture to a small PNG, JPEG or WebP" do
    vehicle = create(:vehicle, dedication: "To boldly go")

    vehicle.plaque_image.attach(io: StringIO.new("not a picture"), filename: "plaque.txt", content_type: "text/plain")
    assert_not vehicle.valid?

    vehicle.plaque_image.attach(io: file_fixture("test.png").open, filename: "plaque.png", content_type: "image/png")
    assert vehicle.valid?
  end

  test "drops the plaque picture with the dedication" do
    vehicle = create(:vehicle, dedication: "To boldly go")
    vehicle.plaque_image.attach(io: file_fixture("test.png").open, filename: "plaque.png", content_type: "image/png")

    vehicle.update!(dedication: "")

    assert_not vehicle.reload.plaque_image.attached?
  end

  test "deletes the plaque picture with the vehicle" do
    vehicle = create(:vehicle, dedication: "To boldly go")
    vehicle.plaque_image.attach(io: file_fixture("test.png").open, filename: "plaque.png", content_type: "image/png")

    Vehicle.delete_with_dependents([vehicle.id])

    assert_not ActiveStorage::Attachment.exists?(record_type: "Vehicle", record_id: vehicle.id, name: "plaque_image")
  end

  test "a destroyed ship is announced as destroyed, and not updated after it" do
    vehicle = create(:vehicle, user: create(:user), notify: true)
    ActionCable.server.expects(:broadcast).with(regexp_matches(/\Ahangar_destroy:/), anything).once

    vehicle.destroy!
  end

  test "editing the location by hand forgets that the game sync set it" do
    location = create(:location)
    vehicle = create(:vehicle)
    vehicle.update!(location_id: location.id, location_synced_at: Time.current)

    assert_not_nil vehicle.reload.location_synced_at

    vehicle.update!(location: "Parked behind the hab")

    assert_nil vehicle.reload.location_synced_at
  end

  test "saving other attributes keeps the location sync mark" do
    location = create(:location)
    vehicle = create(:vehicle)
    vehicle.update!(location_id: location.id, location_synced_at: Time.current)

    vehicle.update!(name: "Endeavour")

    assert_not_nil vehicle.reload.location_synced_at
  end
end
