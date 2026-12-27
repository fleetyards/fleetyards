# frozen_string_literal: true

# The ship components a user holds, by catalogue item: the stock of their
# inventories, and what the hangar sync read from RSI. A crafted batch is held
# apart from the same part bought, and from one of another grade.
class OwnedComponents
  Lot = Data.define(:component_id, :quantity, :inventory, :blueprint, :crafted_qualities) do
    def crafted?
      blueprint.present?
    end
  end

  NET_QUANTITY = InventoryStock::NET_QUANTITY

  def initialize(user)
    @user = user
  end

  def lots
    inventory_lots + synced_lots
  end

  # An entry's position is what it is counted under, and naming a catalogue item
  # is optional: a lot is a component's only where all that was put in names it.
  private def inventory_lots
    rows = InventoryItem.joins(:inventory)
      .where(inventories: {holder_type: @user.class.name, holder_id: @user.id}, unit: "units")
      .group(:inventory_id, :inventory_position_id, *InventoryStock::CRAFTED_COLUMNS)
      .having("#{NET_QUANTITY} >= 1")
      .having("COUNT(DISTINCT (item_type, item_id)) FILTER (WHERE item_id IS NOT NULL) = 1")
      .having("COUNT(*) FILTER (WHERE item_id IS NULL AND entry_type = 0) = 0")
      .having("MIN(item_type) = 'Component'")
      .order(:inventory_id, :inventory_position_id)
      .pluck(:inventory_id, Arel.sql("MIN(item_id::text)"), Arel.sql(NET_QUANTITY), *InventoryStock::CRAFTED_COLUMNS)

    inventories = Inventory.where(id: rows.map(&:first)).includes(vehicle: :model).index_by(&:id)
    recipes = recipes_for(rows)

    rows.map do |inventory_id, component_id, quantity, blueprint_id, qualities|
      blueprint = recipes[[blueprint_id, component_id]] if blueprint_id
      blueprint = nil unless blueprint && fits?(blueprint, qualities)

      Lot.new(component_id:, quantity: quantity.floor, inventory: inventories.fetch(inventory_id),
        blueprint: blueprint&.blueprint, crafted_qualities: blueprint ? qualities.to_h : {})
    end
  end

  # A loadout takes a crafting only from a recipe of the build in force, so a
  # batch whose recipe is gone or reshaped is offered as the plain part.
  private def recipes_for(rows)
    ids = rows.filter_map { |row| row[3] }.uniq
    return {} if ids.empty?

    Blueprint.readable_builds(Blueprint.served_source)
      .where(blueprint_id: ids, craftable_type: "Component")
      .includes(:blueprint, :cost_slots)
      .index_by { |build| [build.blueprint_id, build.craftable_id] }
  end

  private def fits?(build, qualities)
    (qualities.to_h.keys - build.cost_slots.map { |slot| slot.position.to_s }).empty?
  end

  # An item added to an inventory is counted there, and a ship module sits in
  # its ship.
  private def synced_lots
    items = @user.hangar_pledge_items.ship_components.for_inventory.where.not(component_id: nil).to_a
    deposited = HangarPledgeItem.deposits_for(@user, items)

    items.reject { |item| deposited.key?(item.source_key) }
      .group_by(&:component_id)
      .map do |component_id, held|
        Lot.new(component_id:, quantity: held.sum(&:quantity), inventory: nil, blueprint: nil, crafted_qualities: {})
      end
  end
end
