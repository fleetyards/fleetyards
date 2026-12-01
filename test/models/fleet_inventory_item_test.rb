# frozen_string_literal: true

require "test_helper"

class FleetInventoryItemTest < ActiveSupport::TestCase
  setup do
    @inventory = create(:fleet_inventory)
  end

  test "requires a positive quantity" do
    item = build(:fleet_inventory_item, fleet_inventory: @inventory, quantity: 0)

    assert_not item.valid?
  end

  test "keeps a quantity to the thousandth" do
    item = create(:fleet_inventory_item, fleet_inventory: @inventory, quantity: "0.425", unit: :scu)

    assert_equal BigDecimal("0.425"), item.reload.quantity
  end

  test "may be filed under a contract delivering into its inventory" do
    contract = contract_into(@inventory)
    item = build(:fleet_inventory_item, fleet_inventory: @inventory, fleet_contract: contract,
      name: "Titanium", category: :commodity, unit: :scu, quantity: 10)

    assert_predicate item, :valid?
  end

  test "may not be filed under a contract delivering somewhere else" do
    contract = contract_into(create(:fleet_inventory, fleet: @inventory.fleet))
    item = build(:fleet_inventory_item, fleet_inventory: @inventory, fleet_contract: contract,
      name: "Titanium", category: :commodity, unit: :scu, quantity: 10)

    assert_not item.valid?
    assert_includes item.errors.details[:fleet_contract_id], {error: :not_its_destination}
  end

  test "a withdrawal may not be filed under a contract" do
    contract = contract_into(@inventory)
    create(:fleet_inventory_item, fleet_inventory: @inventory, name: "Titanium", quantity: 10, unit: :scu)
    item = build(:fleet_inventory_item, :withdrawal, fleet_inventory: @inventory, fleet_contract: contract,
      name: "Titanium", unit: :scu, quantity: 5)

    assert_not item.valid?
    assert_includes item.errors.details[:fleet_contract_id], {error: :not_a_deposit}
  end

  test "a filed deposit that completes the contract fulfils it" do
    contract = contract_into(@inventory)

    create(:fleet_inventory_item, fleet_inventory: @inventory, fleet_contract: contract,
      name: "Titanium", category: :commodity, unit: :scu, quantity: 10)

    assert_predicate contract.reload, :fulfilled?
  end

  test "renaming a filed deposit onto the line it was meant for fulfils the contract" do
    contract = contract_into(@inventory)
    deposit = create(:fleet_inventory_item, fleet_inventory: @inventory, fleet_contract: contract,
      name: "Titanum", category: :commodity, unit: :scu, quantity: 10)

    assert_predicate contract.reload, :in_progress?

    deposit.update!(name: "Titanium")

    assert_predicate contract.reload, :fulfilled?
  end

  test "rejects a withdrawal exceeding current stock" do
    create(:fleet_inventory_item, fleet_inventory: @inventory, name: "Quantanium", quantity: 10, unit: :scu)

    withdrawal = build(:fleet_inventory_item, :withdrawal,
      fleet_inventory: @inventory, name: "Quantanium", quantity: 11, unit: :scu)

    assert_not withdrawal.valid?
    assert_includes withdrawal.errors[:quantity].join, "exceeds the unassigned stock"
  end

  test "allows a withdrawal within current stock" do
    create(:fleet_inventory_item, fleet_inventory: @inventory, name: "Quantanium", quantity: 10, unit: :scu)

    withdrawal = build(:fleet_inventory_item, :withdrawal,
      fleet_inventory: @inventory, name: "Quantanium", quantity: 10, unit: :scu)

    assert_predicate withdrawal, :valid?
  end

  test "stock is tracked per unit" do
    create(:fleet_inventory_item, fleet_inventory: @inventory, name: "Quantanium", quantity: 10, unit: :scu)

    withdrawal = build(:fleet_inventory_item, :withdrawal,
      fleet_inventory: @inventory, name: "Quantanium", quantity: 1, unit: :units)

    assert_not withdrawal.valid?
  end

  test "stock is tracked per inventory" do
    create(:fleet_inventory_item, fleet_inventory: @inventory, name: "Quantanium", quantity: 10, unit: :scu)

    withdrawal = build(:fleet_inventory_item, :withdrawal,
      fleet_inventory: create(:fleet_inventory), name: "Quantanium", quantity: 1, unit: :scu)

    assert_not withdrawal.valid?
  end

  test "takes its name from a referenced component" do
    component = create(:component, name: "FR-66 Shield Generator")

    item = create(:fleet_inventory_item, fleet_inventory: @inventory, name: nil, item: component)

    assert_equal "FR-66 Shield Generator", item.name
  end

  test "rejects an item type outside the allowed list" do
    fleet = create(:fleet)

    item = build(:fleet_inventory_item, fleet_inventory: @inventory, item_type: "Fleet", item_id: fleet.id)

    assert_not item.valid?
    assert_includes item.errors.attribute_names, :item_type
  end

  test "rejects an item id without an item type" do
    item = build(:fleet_inventory_item, fleet_inventory: @inventory, item_id: SecureRandom.uuid)

    assert_not item.valid?
    assert_includes item.errors.attribute_names, :item_type
  end

  test "accepts a reference to a commodity" do
    commodity = create(:commodity, name: "Gold")

    item = build(:fleet_inventory_item, fleet_inventory: @inventory, name: nil,
      category: :commodity, unit: :scu, item: commodity)

    assert_predicate item, :valid?
    assert_equal "Gold", item.name
  end

  # One table covers weapons, attachments and magazines, so all three ledger
  # categories reference Equipment rather than a catalogue each.
  test "accepts a reference to equipment" do
    equipment = create(:equipment, name: "P4-AR Rifle")

    item = build(:fleet_inventory_item, fleet_inventory: @inventory, name: nil,
      category: :weapon, unit: :units, item: equipment)

    assert_predicate item, :valid?
    assert_equal "P4-AR Rifle", item.name
  end

  test "accepts equipment on an ammunition entry" do
    magazine = create(:equipment, :magazine, name: "P4-AR Magazine")

    item = build(:fleet_inventory_item, fleet_inventory: @inventory, name: nil,
      category: :ammunition, unit: :units, item: magazine)

    assert_predicate item, :valid?
  end

  test "rejects a reference to equipment that does not exist" do
    item = build(:fleet_inventory_item, fleet_inventory: @inventory,
      item_type: "Equipment", item_id: SecureRandom.uuid)

    assert_not item.valid?
    assert_includes item.errors.attribute_names, :item_id
  end

  test "rejects a reference to a commodity that does not exist" do
    item = build(:fleet_inventory_item, fleet_inventory: @inventory,
      item_type: "Commodity", item_id: SecureRandom.uuid)

    assert_not item.valid?
    assert_includes item.errors.attribute_names, :item_id
  end

  test "rejects a reference to a component that does not exist" do
    item = build(:fleet_inventory_item, fleet_inventory: @inventory,
      item_type: "Component", item_id: SecureRandom.uuid)

    assert_not item.valid?
    assert_includes item.errors.attribute_names, :item_id
  end

  test "rejects SCU for a component entry" do
    item = build(:fleet_inventory_item, fleet_inventory: @inventory, category: :component, unit: :scu)

    assert_not item.valid?
    assert_includes item.errors[:unit].join, "must be units for component entries"
  end

  test "rejects units for a commodity entry" do
    item = build(:fleet_inventory_item, fleet_inventory: @inventory, category: :commodity, unit: :units)

    assert_not item.valid?
  end

  test "allows either unit for an other entry" do
    InventoryLedgerEntry::UNITS.each_key do |unit|
      item = build(:fleet_inventory_item, fleet_inventory: @inventory, category: :other, unit: unit)

      assert_predicate item, :valid?
    end
  end

  test "leaves a stored mismatch alone until unit or category is touched" do
    item = build(:fleet_inventory_item, fleet_inventory: @inventory, category: :component, unit: :scu)
    item.save!(validate: false)

    assert item.update(notes: "still fine")
    assert item.update(category: :commodity), "commodity accepts the stored scu unit"

    item.update_column(:category, InventoryLedgerEntry::CATEGORIES[:component])

    assert_not item.reload.update(category: :weapon)
  end

  test "notifies the members who manage the inventory" do
    admin = create(:user)
    fleet = create(:fleet, admins: [admin])
    inventory = create(:fleet_inventory, fleet: fleet)

    assert_difference "Notification.where(user: admin).count", 1 do
      create(:fleet_inventory_item, fleet_inventory: inventory)
    end
  end

  test "notifies the inventory manager on top of the fleet management" do
    manager = create(:user)
    fleet = create(:fleet, admins: [create(:user)], members: [manager])
    inventory = create(:fleet_inventory, fleet: fleet, manager: manager)

    assert_difference "Notification.where(user: manager).count", 1 do
      create(:fleet_inventory_item, fleet_inventory: inventory)
    end
  end

  test "leaves plain members without a notification" do
    member = create(:user)
    fleet = create(:fleet, admins: [create(:user)], members: [member])
    inventory = create(:fleet_inventory, fleet: fleet)

    assert_no_difference "Notification.where(user: member).count" do
      create(:fleet_inventory_item, fleet_inventory: inventory)
    end
  end
  # The rule lives in `InventoryLedgerEntry`, so it applies here too -- these
  # were never mirrored from `inventory_item_test.rb` when it was added.
  test "an entry cannot be renamed out of a position it shares" do
    inventory = create(:fleet_inventory)
    base = {fleet_inventory: inventory, name: "Quantanium", category: :commodity, unit: :scu}
    deposit = create(:fleet_inventory_item, base.merge(quantity: 100))
    create(:fleet_inventory_item, :withdrawal, base.merge(quantity: 30))

    refute deposit.update(name: "Quantanium Ore")
    assert_includes deposit.errors.full_messages.to_s, "update the whole position instead"
    assert_equal "Quantanium", deposit.reload.name
  end

  test "a shared position refuses a category or unit move on one entry" do
    inventory = create(:fleet_inventory)
    base = {fleet_inventory: inventory, name: "Quantanium", category: :commodity, unit: :scu}
    deposit = create(:fleet_inventory_item, base.merge(quantity: 100))
    create(:fleet_inventory_item, base.merge(quantity: 5))

    refute deposit.update(category: :component, unit: :units)
    assert_equal %w[category unit], deposit.errors.attribute_names.map(&:to_s).sort
  end

  test "an entry alone in its position can be renamed" do
    entry = create(:fleet_inventory_item, name: "Quantaniumm", category: :commodity, unit: :scu, quantity: 100)

    assert entry.update(name: "Quantanium")
    assert_equal "Quantanium", entry.reload.name
  end

  test "an entry in another inventory does not count as sharing the position" do
    entry = create(:fleet_inventory_item, name: "Quantanium", category: :commodity, unit: :scu, quantity: 100)
    create(:fleet_inventory_item, name: "Quantanium", category: :commodity, unit: :scu, quantity: 100)

    assert entry.update(name: "Quantanium Ore")
  end

  test "a shared position still allows notes on one entry" do
    inventory = create(:fleet_inventory)
    base = {fleet_inventory: inventory, name: "Quantanium", category: :commodity, unit: :scu}
    deposit = create(:fleet_inventory_item, base.merge(quantity: 100))
    create(:fleet_inventory_item, :withdrawal, base.merge(quantity: 30))

    assert deposit.update(notes: "moved to hold 2")
  end

  private def contract_into(inventory)
    contract = create(:fleet_contract, :in_progress, fleet: inventory.fleet, destination_fleet_inventory: inventory)
    contract.fleet_contract_items.destroy_all
    create(:fleet_contract_item, fleet_contract: contract,
      name: "Titanium", category: :commodity, unit: :scu, quantity: 10)
    contract
  end
end
