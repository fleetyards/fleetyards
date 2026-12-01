# frozen_string_literal: true

class CreateFleetAwards < ActiveRecord::Migration[8.1]
  def change
    create_table :fleet_award_tracks, id: :uuid do |t|
      t.references :fleet, type: :uuid, null: false, index: false,
        foreign_key: {on_delete: :cascade}
      t.string :name, null: false
      t.string :catalogue_key
      # Byte order, because a lexorank is compared character by character.
      t.text :rank, null: false, collation: "C"
      t.timestamps
    end

    add_index :fleet_award_tracks, "fleet_id, lower((name)::text)",
      unique: true, name: "index_fleet_award_tracks_on_fleet_id_and_lower_name"
    add_index :fleet_award_tracks, %i[fleet_id rank], unique: true
    add_index :fleet_award_tracks, %i[fleet_id catalogue_key], unique: true, where: "catalogue_key IS NOT NULL"

    create_table :fleet_awards, id: :uuid do |t|
      t.references :fleet, type: :uuid, null: false, index: false,
        foreign_key: {on_delete: :cascade}
      t.references :fleet_award_track, type: :uuid, null: true, index: true,
        foreign_key: {on_delete: :cascade}
      t.string :kind, null: false
      t.string :name, null: false
      t.text :description
      t.string :color
      t.string :symbol
      t.string :catalogue_key
      t.string :discord_role_id
      # The lexorank's group: the track for a rank, otherwise the fleet's list
      # of that kind. One column, because lexorank groups by one.
      t.string :rank_group, null: false
      t.text :rank, null: false, collation: "C"
      t.timestamps
    end

    # A navy Lieutenant and a marine Lieutenant are two awards with one name.
    add_index :fleet_awards,
      "fleet_id, COALESCE(fleet_award_track_id, '00000000-0000-0000-0000-000000000000'::uuid), lower((name)::text)",
      unique: true, name: "index_fleet_awards_on_fleet_track_and_lower_name"
    add_index :fleet_awards, %i[rank_group rank], unique: true
    add_index :fleet_awards, %i[fleet_id catalogue_key], unique: true, where: "catalogue_key IS NOT NULL"
  end
end
