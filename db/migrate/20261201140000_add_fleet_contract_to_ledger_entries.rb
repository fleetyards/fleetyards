# frozen_string_literal: true

# A deposit made straight into a contract's destination can be filed under the
# contract, the way a transfer can, so goods gathered in place count towards
# it. The contributor is written down at creation for the same reason it is on
# a transfer: it is whose share of the reward the goods earn.
class AddFleetContractToLedgerEntries < ActiveRecord::Migration[8.1]
  TABLES = %i[inventory_items fleet_inventory_items].freeze

  def change
    TABLES.each do |table|
      add_column table, :fleet_contract_id, :uuid
      add_column table, :fleet_contract_contributor_id, :uuid

      add_foreign_key table, :fleet_contracts, on_delete: :nullify
      add_foreign_key table, :users, column: :fleet_contract_contributor_id, on_delete: :nullify

      add_index table, :fleet_contract_id, where: "fleet_contract_id IS NOT NULL"
      add_index table, :fleet_contract_contributor_id, where: "fleet_contract_contributor_id IS NOT NULL"
    end
  end
end
