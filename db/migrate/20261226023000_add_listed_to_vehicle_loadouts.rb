# frozen_string_literal: true

class AddListedToVehicleLoadouts < ActiveRecord::Migration[8.1]
  def change
    add_column :vehicle_loadouts, :listed, :boolean, default: false, null: false
    add_index :vehicle_loadouts, :model_id, where: "listed", name: "index_vehicle_loadouts_on_model_id_when_listed"
  end
end
