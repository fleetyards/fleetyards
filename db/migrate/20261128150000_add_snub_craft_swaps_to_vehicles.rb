# frozen_string_literal: true

class AddSnubCraftSwapsToVehicles < ActiveRecord::Migration[8.1]
  def change
    add_column :vehicles, :snub_craft_swaps, :jsonb
  end
end
