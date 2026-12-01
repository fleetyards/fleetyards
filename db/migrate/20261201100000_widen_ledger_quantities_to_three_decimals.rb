# frozen_string_literal: true

# The game reports cargo to the thousandth of an SCU. Precision grows with the
# scale so the largest whole quantity stays what it was.
class WidenLedgerQuantitiesToThreeDecimals < ActiveRecord::Migration[8.1]
  TABLES = %i[inventory_items fleet_inventory_items fleet_contract_items].freeze

  def up
    TABLES.each do |table|
      change_column table, :quantity, :decimal, precision: 16, scale: 3, default: "0.0", null: false
    end
  end

  # Narrowing would round every thousandth away, and a contract line below
  # 0.005 would round to zero against its positive-quantity check.
  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
