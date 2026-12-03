# frozen_string_literal: true

class CreateFleetMembershipAwards < ActiveRecord::Migration[8.1]
  def change
    create_table :fleet_membership_awards, id: :uuid do |t|
      t.references :fleet_membership, type: :uuid, null: false, index: true,
        foreign_key: {on_delete: :cascade}
      t.references :fleet_award, type: :uuid, null: false, index: true,
        foreign_key: {on_delete: :cascade}
      # Copied from the award, so the database holds a member to one step per
      # track even when two promotions race.
      t.references :fleet_award_track, type: :uuid, null: true, index: false,
        foreign_key: {on_delete: :cascade}
      t.references :awarded_by, type: :uuid, null: true, index: false,
        foreign_key: {to_table: :users, on_delete: :nullify}
      t.text :note
      t.datetime :awarded_at, null: false
      t.datetime :expires_at
      t.timestamps
    end

    add_index :fleet_membership_awards, %i[fleet_membership_id fleet_award_track_id],
      unique: true, where: "fleet_award_track_id IS NOT NULL",
      name: "index_fleet_membership_awards_one_step_per_track"
  end
end
