# frozen_string_literal: true

class CreateFleetEventSlotRequiredAwards < ActiveRecord::Migration[8.1]
  def change
    create_table :fleet_event_slot_required_awards, id: :uuid do |t|
      t.references :fleet_event_slot, type: :uuid, null: false, index: false,
        foreign_key: {on_delete: :cascade}
      t.references :fleet_award, type: :uuid, null: false, index: true,
        foreign_key: {on_delete: :cascade}
      t.timestamps
    end

    add_index :fleet_event_slot_required_awards, %i[fleet_event_slot_id fleet_award_id],
      unique: true, name: "index_fleet_event_slot_required_awards_uniqueness"
  end
end
