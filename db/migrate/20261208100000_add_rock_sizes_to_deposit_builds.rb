# frozen_string_literal: true

class AddRockSizesToDepositBuilds < ActiveRecord::Migration[8.1]
  def change
    change_table :deposit_builds, bulk: true do |t|
      t.decimal :scu_min, precision: 15, scale: 4
      t.decimal :scu_max, precision: 15, scale: 4
      t.decimal :mass_min, precision: 15, scale: 4
      t.decimal :mass_max, precision: 15, scale: 4
      t.decimal :decay_per_mass, precision: 7, scale: 4
    end

    add_column :ore_builds, :density, :decimal, precision: 7, scale: 3
  end
end
