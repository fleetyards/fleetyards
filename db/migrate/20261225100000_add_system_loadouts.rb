# frozen_string_literal: true

class AddSystemLoadouts < ActiveRecord::Migration[8.1]
  def change
    add_column :vehicle_loadouts, :sc_key, :string
    add_column :vehicle_loadouts, :sc_version, :string
    add_index :vehicle_loadouts, :sc_key, unique: true
  end
end
