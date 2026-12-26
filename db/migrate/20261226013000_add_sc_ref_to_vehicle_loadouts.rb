# frozen_string_literal: true

class AddScRefToVehicleLoadouts < ActiveRecord::Migration[8.1]
  def change
    add_column :vehicle_loadouts, :sc_ref, :string
    add_index :vehicle_loadouts, :sc_ref
  end
end
