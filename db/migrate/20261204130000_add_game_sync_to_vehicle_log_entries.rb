# frozen_string_literal: true

class AddGameSyncToVehicleLogEntries < ActiveRecord::Migration[8.1]
  def change
    change_table :vehicle_log_entries, bulk: true do |t|
      t.integer :source, null: false, default: 0
      t.uuid :external_id
      t.integer :channel
      t.jsonb :data
    end

    add_index :vehicle_log_entries, %i[vehicle_id external_id], unique: true, where: "external_id IS NOT NULL"
    add_index :vehicle_log_entries, :source, where: "source <> 0"
  end
end
