# frozen_string_literal: true

require "test_helper"

class InventoryTest < ActiveSupport::TestCase
  setup do
    @user = create(:user)
    @inventory = create(:inventory, holder: @user, name: "Area 18 Locker")
  end

  test "takes a capacity" do
    @inventory.update!(capacity_scu: 500)

    assert_equal 500, @inventory.reload.capacity_scu

    @inventory.update!(capacity_scu: nil)

    assert_nil @inventory.reload.capacity_scu
  end

  test "holds what fits in the room it is kept in, whatever capacity it was given" do
    @inventory.update!(capacity_scu: 500, dimensions: {x: 10, y: 7.5, z: 5})

    assert_equal({x: 10.0, y: 7.5, z: 5.0}, @inventory.reload.dimensions)
    assert_equal 8 * 6 * 4, @inventory.capacity_scu

    @inventory.update!(dimensions: {x: 8.75, y: 3.7, z: 1.25})

    assert_equal 7 * 2 * 1, @inventory.reload.capacity_scu
  end

  test "refuses a room with a side shorter than one SCU" do
    @inventory.dimensions = {x: 10, y: 1, z: 5}

    assert_not @inventory.valid?
    assert_includes @inventory.errors.attribute_names, :dimension_y
  end

  test "wants all three of a room's measures or none" do
    @inventory.dimension_x = 10

    assert_not @inventory.valid?
    assert_includes @inventory.errors.attribute_names, :dimension_y
  end

  test "refuses a capacity that is not a whole positive number" do
    [0, -5, 2.5].each do |capacity_scu|
      @inventory.capacity_scu = capacity_scu

      assert_not @inventory.valid?, capacity_scu.inspect
    end
  end

  test "leaves a ship's inventory to its ship's hold" do
    inventory = build(:inventory, holder: @user, vehicle: create(:vehicle, user: @user), capacity_scu: 100)

    assert_not inventory.valid?
    assert_includes inventory.errors.attribute_names, :capacity_scu
  end

  test "generates a slug from the name" do
    assert_equal "area-18-locker", @inventory.slug
  end

  test "names are unique per user but not across users" do
    duplicate = build(:inventory, holder: @user, name: "area 18 locker")

    assert_not duplicate.valid?

    other = build(:inventory, holder: create(:user), name: "Area 18 Locker")

    assert_predicate other, :valid?
  end

  test "current_stock nets deposits against withdrawals" do
    create(:inventory_item, inventory: @inventory, name: "Quantanium", quantity: 100, unit: :scu)
    create(:inventory_item, inventory: @inventory, name: "Quantanium", quantity: 30, unit: :scu, entry_type: :withdrawal)
    create(:inventory_item, inventory: @inventory, name: "Titanium", quantity: 20, unit: :scu)

    stock = @inventory.current_stock

    assert_equal 70, stock.find { |s| s.name == "Quantanium" }.net_quantity
    assert_equal 20, stock.find { |s| s.name == "Titanium" }.net_quantity
  end

  test "current_stock omits fully withdrawn entries" do
    create(:inventory_item, inventory: @inventory, name: "Quantanium", quantity: 50, unit: :scu)
    create(:inventory_item, inventory: @inventory, name: "Quantanium", quantity: 50, unit: :scu, entry_type: :withdrawal)

    assert_empty @inventory.current_stock
  end

  test "destroying the inventory destroys its ledger entries" do
    create_list(:inventory_item, 2, inventory: @inventory)

    assert_difference "InventoryItem.count", -2 do
      @inventory.destroy
    end
  end

  test "ship inventories are exempt from the name uniqueness rule" do
    model = create(:model, name: "Ironclad")
    first = create(:vehicle, user: @user, model:)
    second = create(:vehicle, user: @user, model:)

    create(:inventory, holder: @user, vehicle: first, name: "Ironclad Inventory")
    duplicate = build(:inventory, holder: @user, vehicle: second, name: "Ironclad Inventory")

    assert_predicate duplicate, :valid?
    assert_nothing_raised { duplicate.save! }
  end

  test "a vehicle holds at most one inventory" do
    vehicle = create(:vehicle, user: @user)
    create(:inventory, holder: @user, vehicle:)

    assert_raises ActiveRecord::RecordNotUnique do
      create(:inventory, holder: @user, vehicle:, name: "Second Hold")
    end
  end

  test "the default name falls back from the ship name to the model name" do
    model = create(:model, name: "Ironclad")

    assert_equal "Ironclad Inventory", create(:vehicle, user: @user, model:).default_inventory_name
    assert_equal(
      "Rustbucket Inventory",
      create(:vehicle, user: @user, model:, name: "Rustbucket").default_inventory_name
    )
  end

  test "selling the ship keeps the stock and remembers where it was" do
    vehicle = create(:vehicle, user: @user, model: create(:model, name: "Ironclad"))
    inventory = create(:inventory, holder: @user, vehicle:, name: "Ironclad Inventory")
    create(:inventory_item, inventory:, name: "Quantanium", quantity: 42, unit: :scu)

    assert_no_difference ["Inventory.count", "InventoryItem.count"] do
      vehicle.destroy
    end

    inventory.reload

    assert_nil inventory.vehicle_id
    assert_equal "Ironclad", inventory.location
    assert_equal "Ironclad Inventory", inventory.name
  end

  test "provisioning names the inventory after the ship and is idempotent" do
    vehicle = create(:vehicle, user: @user, model: create(:model, name: "Ironclad"))

    inventory = assert_difference("Inventory.count", 1) do
      Inventory.provision_for(vehicle, holder: @user)
    end

    assert_equal "Ironclad Inventory", inventory.name

    assert_no_difference "Inventory.count" do
      assert_equal inventory, Inventory.provision_for(vehicle, holder: @user)
    end
  end

  test "a first deposit that loses the race adopts the row the winner wrote" do
    vehicle = create(:vehicle, user: @user)
    winner = Inventory.create!(holder: @user, vehicle:, name: "Winner")

    # Going straight at `create_for` is what a request whose existence check came
    # back empty does, and the row being there already is the race it lost. The
    # surrounding transaction is the deposit it is in the middle of writing.
    inventory = assert_no_difference "Inventory.count" do
      Inventory.transaction { Inventory.create_for(vehicle, holder: @user) }
    end

    assert_equal winner, inventory
    assert_predicate create(:inventory_item, inventory:), :persisted?
  end

  test "an existing location survives the ship being sold" do
    vehicle = create(:vehicle, user: @user)
    inventory = create(:inventory, holder: @user, vehicle:, location: "Port Olisar")

    vehicle.destroy

    assert_equal "Port Olisar", inventory.reload.location
  end
  # A rename used to rewrite every entry of a position and file nothing, which
  # left no trace. It moves one row now, so one version records it.
  test "update_stock_item files one version, on the position" do
    stock_item = stock_position(quantity: 100, withdrawn: 30)

    assert_difference -> { position_versions(stock_item).count }, 1 do
      @inventory.update_stock_item(stock_item, {name: "Quantanium Ore"})
    end
  end

  test "update_stock_item files nothing on the entries themselves" do
    stock_item = stock_position(quantity: 100, withdrawn: 30)

    assert_no_difference -> { entry_versions.count } do
      @inventory.update_stock_item(stock_item, {name: "Quantanium Ore"})
    end
  end

  test "update_stock_item records the old and the new name" do
    stock_item = stock_position(quantity: 100)

    @inventory.update_stock_item(stock_item, {name: "Quantanium Ore"})

    version = position_versions(stock_item).last

    assert_equal "update", version.event
    assert_equal ["Quantanium", "Quantanium Ore"], version.changeset["name"]
  end

  test "update_stock_item records a category and unit move as well" do
    stock_item = stock_position(quantity: 100)

    @inventory.update_stock_item(stock_item, {category: "component", unit: "units"})

    changeset = position_versions(stock_item).last.changeset

    assert_equal ["commodity", "component"], changeset["category"]
    assert_equal ["scu", "units"], changeset["unit"]
  end

  # The point of the version is to answer what the position used to be, so
  # `object` has to hold the state before the change rather than after it.
  test "update_stock_item versions reify to the position as it was" do
    stock_item = stock_position(quantity: 100)

    @inventory.update_stock_item(stock_item, {name: "Quantanium Ore", category: "component", unit: "units"})

    was = position_versions(stock_item).last.reify

    assert_equal "Quantanium", was.name
    assert_equal "commodity", was.category
    assert_equal "scu", was.unit
  end

  # The address moves with the identity, and the version records that too, so
  # an old link can be traced to where it went.
  test "update_stock_item records the address it moved to" do
    stock_item = stock_position(quantity: 100)

    @inventory.update_stock_item(stock_item, {name: "Quantanium Ore"})

    assert_equal(
      ["quantanium--commodity--scu", "quantanium-ore--commodity--scu"],
      position_versions(stock_item).last.changeset["slug"]
    )
  end

  test "update_stock_item attributes the move to the acting user" do
    stock_item = stock_position(quantity: 100)
    PaperTrail.request.whodunnit = @user.id

    @inventory.update_stock_item(stock_item, {name: "Quantanium Ore"})

    assert_equal @user.id, position_versions(stock_item).last.whodunnit
  end

  test "update_stock_item files nothing for a rejected change" do
    stock_item = stock_position(quantity: 100)

    assert_no_difference -> { position_versions(stock_item).count } do
      changed = @inventory.update_stock_item(stock_item, {name: "  "})

      assert_predicate changed, :invalid?
    end

    assert_equal ["Quantanium"], @inventory.inventory_items.reload.pluck(:name)
  end

  # Re-submitting the name a position already has moves nothing, and a version
  # whose changeset says only `updated_at` is the noise
  # `Maintenance::DropChangelessVersionsTask` exists to clear out again.
  test "update_stock_item files nothing when the position does not move" do
    stock_item = stock_position(quantity: 100)

    assert_no_difference -> { position_versions(stock_item).count } do
      @inventory.update_stock_item(stock_item, {name: "Quantanium"})
    end
  end

  # The entries' own copies of the identity still move with it: the previous
  # release reads them and `withdrawal_does_not_exceed_stock` checks them.
  test "update_stock_item moves a shared position the entries could not move themselves" do
    stock_item = stock_position(quantity: 100, withdrawn: 30)

    changed = @inventory.update_stock_item(stock_item, {name: "Quantanium Ore"})

    assert_predicate changed, :valid?
    assert_equal ["Quantanium Ore"], @inventory.inventory_items.reload.pluck(:name).uniq
  end

  # Renaming onto an identity that already exists merges the two, which the old
  # group-key behaviour did implicitly and a row has to do on purpose.
  test "update_stock_item merges into a position that already holds that identity" do
    stock_item = stock_position(quantity: 100)
    create(:inventory_item, inventory: @inventory, name: "Titanium", category: :commodity, unit: :scu, quantity: 5)

    assert_difference "InventoryPosition.count", -1 do
      @inventory.update_stock_item(stock_item, {name: "Titanium"})
    end

    merged = @inventory.stock_item(InventoryStockItem.slug_for(name: "Titanium", category: "commodity", unit: "scu"))

    assert_equal 105, merged.net_quantity
    assert_equal 2, merged.entries_count
  end

  test "update_stock_item leaves other positions alone" do
    stock_item = stock_position(quantity: 100)
    create(:inventory_item, inventory: @inventory, name: "Titanium", category: :commodity, unit: :scu, quantity: 5)
    titanium = @inventory.positions.find_by(name: "Titanium")

    @inventory.update_stock_item(stock_item, {name: "Quantanium Ore"})

    assert_empty PaperTrail::Version.where(item_type: "InventoryPosition", item_id: titanium.id, event: "update")
  end

  test "destroy_stock_item takes the position with the entries" do
    stock_item = stock_position(quantity: 100, withdrawn: 30)

    assert_difference "InventoryItem.count", -2 do
      assert_difference "InventoryPosition.count", -1 do
        @inventory.destroy_stock_item(stock_item)
      end
    end
  end

  test "update_stock_item keeps a catalogue position's name and category" do
    gem = create(:commodity, name: "Hadanite", counted: true)
    create(:inventory_item, inventory: @inventory, item: gem,
      name: "Hadanite", category: :commodity, unit: :scu, quantity: 4)

    stock_item = @inventory.stock_item(
      InventoryStockItem.slug_for(name: "Hadanite", category: "commodity", unit: "scu")
    )

    changed = @inventory.update_stock_item(stock_item, {name: "Shiny rock", category: "other"})

    assert_includes changed.errors[:name], "is set by the catalogue item"
    assert_includes changed.errors[:category], "is set by the catalogue item"
    assert_equal ["Hadanite"], @inventory.inventory_items.reload.pluck(:name).uniq
  end

  # A game build that renames the record leaves the position on the old name;
  # following it is the one rename the catalogue allows.
  test "a catalogue position may take its record's current name" do
    stock_item = stock_position(quantity: 100)
    renamed = Struct.new(:name).new("Quantanium Ore")

    change = InventoryStockItemChange.new(stock_item, {name: "Quantanium Ore"}, items: [renamed])

    assert_predicate change, :valid?
  end

  # The reference entry is the newest one, so a free-text deposit landing last
  # must not hide the catalogue record an older entry points at.
  test "catalogue_identity? reads every entry of the position" do
    gem = create(:commodity, name: "Hadanite", counted: true)
    create(:inventory_item, inventory: @inventory, item: gem,
      name: "Hadanite", category: :commodity, unit: :scu, quantity: 4, created_at: 1.day.ago)
    create(:inventory_item, inventory: @inventory,
      name: "Hadanite", category: :commodity, unit: :scu, quantity: 1)

    stock_item = @inventory.stock_item(
      InventoryStockItem.slug_for(name: "Hadanite", category: "commodity", unit: "scu")
    )

    assert_nil stock_item.item
    assert_predicate stock_item, :catalogue_identity?
  end

  test "update_stock_item still renames a free-text position" do
    stock_item = stock_position(quantity: 100)

    assert_predicate @inventory.update_stock_item(stock_item, {name: "Quantanium Ore"}), :valid?
  end

  # The rename validator is the second gate on the pairing, and it runs off the
  # position rather than off an entry -- so it has to reach the item the same
  # way, or a position the picker now offers to move into pieces is rejected.
  test "update_stock_item moves a counted commodity position into pieces" do
    gem = create(:commodity, name: "Hadanite", counted: true)
    create(:inventory_item, inventory: @inventory, item: gem,
      name: "Hadanite", category: :commodity, unit: :scu, quantity: 4)

    stock_item = @inventory.stock_item(
      InventoryStockItem.slug_for(name: "Hadanite", category: "commodity", unit: "scu")
    )

    changed = @inventory.update_stock_item(stock_item, {unit: "units"})

    assert_predicate changed, :valid?
  end

  test "update_stock_item refuses pieces for a bulk commodity position" do
    iron = create(:commodity, name: "Iron", counted: false)
    create(:inventory_item, inventory: @inventory, item: iron,
      name: "Iron", category: :commodity, unit: :scu, quantity: 4)

    stock_item = @inventory.stock_item(
      InventoryStockItem.slug_for(name: "Iron", category: "commodity", unit: "scu")
    )

    changed = @inventory.update_stock_item(stock_item, {unit: "units"})

    assert_not_predicate changed, :valid?
  end

  # A position is identified by name, category and unit, so entries pointing at
  # different things -- or at nothing -- share one. `move_position` writes the
  # new unit to every one of them with `update_all`, which skips validation, so
  # authorising the move from a single reference entry leaves the others
  # holding a pairing their own validator forbids.
  test "update_stock_item refuses pieces when another entry in the position points at nothing" do
    gem = create(:commodity, name: "Hadanite", counted: true)
    create(:inventory_item, inventory: @inventory, name: "Hadanite",
      category: :commodity, unit: :scu, quantity: 2)
    create(:inventory_item, inventory: @inventory, item: gem, name: "Hadanite",
      category: :commodity, unit: :scu, quantity: 3)

    stock_item = @inventory.stock_item(
      InventoryStockItem.slug_for(name: "Hadanite", category: "commodity", unit: "scu")
    )

    changed = @inventory.update_stock_item(stock_item, {unit: "units"})

    assert_not_predicate changed, :valid?
    assert_equal ["scu"], @inventory.inventory_items.distinct.pluck(:unit)
  end

  # The other direction: every entry pointing at the same counted commodity, so
  # nothing in the position objects and the move goes through.
  test "update_stock_item moves a position into pieces when every entry agrees" do
    gem = create(:commodity, name: "Hadanite", counted: true)
    2.times do
      create(:inventory_item, inventory: @inventory, item: gem, name: "Hadanite",
        category: :commodity, unit: :scu, quantity: 2)
    end

    stock_item = @inventory.stock_item(
      InventoryStockItem.slug_for(name: "Hadanite", category: "commodity", unit: "scu")
    )

    changed = @inventory.update_stock_item(stock_item, {unit: "units"})

    assert_predicate changed, :valid?
    assert_equal ["units"], @inventory.inventory_items.distinct.pluck(:unit)
  end

  # A bulk commodity in the same position holds it to SCU even though the
  # reference entry is a counted one.
  test "update_stock_item refuses pieces when another entry is a bulk commodity" do
    gem = create(:commodity, name: "Hadanite", counted: true)
    iron = create(:commodity, name: "Iron", counted: false)
    create(:inventory_item, inventory: @inventory, item: iron, name: "Hadanite",
      category: :commodity, unit: :scu, quantity: 2)
    create(:inventory_item, inventory: @inventory, item: gem, name: "Hadanite",
      category: :commodity, unit: :scu, quantity: 3)

    stock_item = @inventory.stock_item(
      InventoryStockItem.slug_for(name: "Hadanite", category: "commodity", unit: "scu")
    )

    assert_not_predicate @inventory.update_stock_item(stock_item, {unit: "units"}), :valid?
  end

  # The move is an `update_all`, so the entry set it writes has to be the one
  # that was validated. Holding the inventory row is what stops a deposit
  # joining the position in between -- the same row every entry save takes.
  test "update_stock_item holds the inventory while it resolves and moves" do
    gem = create(:commodity, name: "Hadanite", counted: true)
    create(:inventory_item, inventory: @inventory, item: gem, name: "Hadanite",
      category: :commodity, unit: :scu, quantity: 2)

    stock_item = @inventory.stock_item(
      InventoryStockItem.slug_for(name: "Hadanite", category: "commodity", unit: "scu")
    )

    locked = false
    @inventory.define_singleton_method(:with_lock) do |&block|
      locked = true
      super(&block)
    end

    assert_predicate @inventory.update_stock_item(stock_item, {unit: "units"}), :valid?
    assert locked, "the move has to run under the inventory lock"
  end

  # One query per catalogue rather than per reference: a position naming a
  # commodity, a component and a piece of equipment costs three either way,
  # but naming twelve commodities has to stay at one.
  test "update_stock_item resolves a position's references in one query per catalogue" do
    commodities = Array.new(4) { |at| create(:commodity, name: "Ore #{at}", counted: false) }
    commodities.each do |commodity|
      create(:inventory_item, inventory: @inventory, item: commodity, name: "Mixed",
        category: :commodity, unit: :scu, quantity: 1)
    end

    stock_item = @inventory.stock_item(
      InventoryStockItem.slug_for(name: "Mixed", category: "commodity", unit: "scu")
    )

    queries = 0
    counter = ->(_name, _start, _finish, _id, payload) {
      queries += 1 if payload[:sql]&.include?("FROM \"commodities\"")
    }

    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") do
      @inventory.update_stock_item(stock_item, {name: "Mixed Ore"})
    end

    assert_equal 1, queries, "four references must not cost four lookups"
  end

  private def stock_position(quantity:, withdrawn: nil)
    create(:inventory_item, inventory: @inventory,
      name: "Quantanium", category: :commodity, unit: :scu, quantity:)

    if withdrawn.present?
      create(:inventory_item, :withdrawal, inventory: @inventory,
        name: "Quantanium", category: :commodity, unit: :scu, quantity: withdrawn)
    end

    PaperTrail::Version.delete_all

    @inventory.stock_item(InventoryStockItem.slug_for(name: "Quantanium", category: "commodity", unit: "scu"))
  end

  private def position_versions(stock_item)
    PaperTrail::Version.where(item_type: "InventoryPosition", item_id: stock_item.position_id).order(:created_at)
  end

  private def entry_versions
    PaperTrail::Version.where(item_type: "InventoryItem", item_id: @inventory.inventory_items.select(:id))
  end
  test "personal_for creates the personal inventory once" do
    personal = Inventory.personal_for(@user)

    assert_predicate personal, :personal?
    assert_equal Inventory::PERSONAL_NAME, personal.name
    assert_equal personal, Inventory.personal_for(@user)
    assert_equal 1, @user.inventories.where(personal: true).count
  end

  test "personal_for adopts an inventory the user already named that way" do
    existing = create(:inventory, holder: @user, name: "personal inventory")

    assert_no_difference -> { Inventory.count } do
      assert_equal existing, Inventory.personal_for(@user)
    end

    assert_predicate existing.reload, :personal?
  end

  test "personal_for leaves other users' inventories alone" do
    other = create(:inventory, holder: create(:user), name: Inventory::PERSONAL_NAME)

    personal = Inventory.personal_for(@user)

    assert_not_equal other, personal
    assert_not_predicate other.reload, :personal?
  end

  test "the personal inventory cannot be renamed" do
    personal = Inventory.personal_for(@user)

    assert_not personal.update(name: "Something else")
    assert_includes personal.errors.details[:name].pluck(:error), :personal_inventory_name
    assert personal.reload.update(description: "Still editable")
  end

  test "the personal inventory cannot be destroyed" do
    personal = Inventory.personal_for(@user)

    assert_not personal.destroy
    assert Inventory.exists?(personal.id)
  end

  test "the personal inventory goes with the account" do
    personal = Inventory.personal_for(@user)

    @user.destroy!

    assert_not Inventory.exists?(personal.id)
  end
end
