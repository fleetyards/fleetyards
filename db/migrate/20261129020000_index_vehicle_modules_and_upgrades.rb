# frozen_string_literal: true

class IndexVehicleModulesAndUpgrades < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  # Every hangar, export and ship deletion reads these by vehicle, and without
  # an index each read scans the whole table. Concurrently, because a hangar
  # import writes to both while a plain build would block it.
  def change
    add_index :vehicle_modules, :vehicle_id, algorithm: :concurrently, if_not_exists: true
    add_index :vehicle_modules, :model_module_id, algorithm: :concurrently, if_not_exists: true
    add_index :vehicle_upgrades, :vehicle_id, algorithm: :concurrently, if_not_exists: true
    add_index :vehicle_upgrades, :model_upgrade_id, algorithm: :concurrently, if_not_exists: true
  end
end
