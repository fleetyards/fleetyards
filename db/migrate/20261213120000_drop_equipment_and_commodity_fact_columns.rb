# frozen_string_literal: true

# Equipment and commodities read every game fact off their builds, and the
# release before this one already ignored these columns, so nothing still
# running reads them while this migrates.
class DropEquipmentAndCommodityFactColumns < ActiveRecord::Migration[8.1]
  def change
    remove_index :equipment, :manufacturer_id, name: "index_equipment_on_manufacturer_id"
    remove_index :equipment, :equipment_type, name: "index_equipment_on_equipment_type"
    remove_index :equipment, :item_type, name: "index_equipment_on_item_type"
    remove_index :equipment, :slot, name: "index_equipment_on_slot"
    remove_column :equipment, :manufacturer_id, :uuid
    remove_column :equipment, :name, :string
    remove_column :equipment, :description, :text
    remove_column :equipment, :equipment_type, :string
    remove_column :equipment, :item_type, :string
    remove_column :equipment, :sub_type, :string
    remove_column :equipment, :weapon_class, :string
    remove_column :equipment, :size, :string
    remove_column :equipment, :grade, :string
    remove_column :equipment, :slot, :integer
    remove_column :equipment, :hidden, :boolean, default: false
    remove_column :equipment, :rate_of_fire, :decimal, precision: 15, scale: 2
    remove_column :equipment, :range, :decimal, precision: 15, scale: 2
    remove_column :equipment, :storage, :decimal, precision: 15, scale: 2
    remove_column :equipment, :damage_reduction, :decimal, precision: 15, scale: 2
    remove_column :equipment, :temperature_rating, :string
    remove_column :equipment, :radiation_protection, :decimal, precision: 15, scale: 2
    remove_column :equipment, :radiation_scrub_rate, :decimal, precision: 15, scale: 2
    remove_column :equipment, :g_force_tolerance, :decimal, precision: 15, scale: 2
    remove_column :equipment, :core_compatibility, :integer
    remove_column :equipment, :backpack_compatibility, :integer
    remove_column :equipment, :volume, :decimal, precision: 15, scale: 6
    remove_column :equipment, :volume_dimensions, :jsonb
    remove_column :equipment, :fit, :jsonb
    remove_column :equipment, :inventory, :jsonb
    remove_column :equipment, :stats, :jsonb
    remove_column :equipment, :alpha_damage, :decimal, precision: 15, scale: 2
    remove_column :equipment, :dps, :decimal, precision: 15, scale: 2

    remove_index :commodities, :commodity_type, name: "index_commodities_on_commodity_type"
    remove_column :commodities, :name, :string
    remove_column :commodities, :commodity_type, :string
    remove_column :commodities, :description, :text
    remove_column :commodities, :counted, :boolean, default: false, null: false
    remove_column :commodities, :piece_volume, :decimal, precision: 16, scale: 8
    remove_column :commodities, :consumable, :boolean, default: false, null: false
    remove_column :commodities, :container_sizes, :decimal, precision: 16, scale: 8, default: [], null: false, array: true
  end
end
