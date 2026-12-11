# frozen_string_literal: true

class AddCapacityToInventories < ActiveRecord::Migration[8.1]
  def change
    %i[inventories fleet_inventories].each do |table|
      change_table table, bulk: true do |t|
        t.integer :capacity_scu
        t.decimal :dimension_x, precision: 8, scale: 2
        t.decimal :dimension_y, precision: 8, scale: 2
        t.decimal :dimension_z, precision: 8, scale: 2
      end
    end
  end
end
