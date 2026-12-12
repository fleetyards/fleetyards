# frozen_string_literal: true

# Where a player stood each crate of a position in the 3D view, by hand: the
# hold, the corner cell, which way round it is turned and its size. Anything
# without one is packed automatically around the rest.
class AddPlacementsToInventoryPositions < ActiveRecord::Migration[8.1]
  def change
    add_column :inventory_positions, :placements, :jsonb, null: false, default: []
    add_column :fleet_inventory_positions, :placements, :jsonb, null: false, default: []
  end
end
