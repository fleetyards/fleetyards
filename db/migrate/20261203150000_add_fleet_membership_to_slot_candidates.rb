# frozen_string_literal: true

class AddFleetMembershipToSlotCandidates < ActiveRecord::Migration[8.1]
  TABLES = {
    mission_slot_candidates: :mission_slot_id,
    fleet_event_slot_candidates: :fleet_event_slot_id
  }.freeze

  def change
    TABLES.each do |table, slot_column|
      add_reference table, :fleet_membership, type: :uuid, foreign_key: {on_delete: :cascade}
      change_column_null table, :fleet_squadron_membership_id, true
      add_index table, [slot_column, :fleet_membership_id], unique: true,
        name: "index_#{table}_on_slot_and_fleet_membership"
      add_check_constraint table, "num_nonnulls(fleet_squadron_membership_id, fleet_membership_id) = 1",
        name: "#{table}_one_member"
    end
  end
end
