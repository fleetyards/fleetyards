# frozen_string_literal: true

class CreateBeacons < ActiveRecord::Migration[8.1]
  def change
    create_table :beacons, id: :uuid do |t|
      t.references :user, type: :uuid, null: false, foreign_key: true, index: false
      t.string :kind, null: false
      t.string :note, null: false, default: ""
      t.bigint :reward
      t.integer :helpers_wanted, null: false, default: 1
      t.string :squad_code
      t.boolean :friends, null: false, default: false
      t.jsonb :place
      t.jsonb :position
      t.string :shard
      t.datetime :expires_at, null: false
      t.datetime :closed_at
      t.string :outcome

      t.timestamps

      t.index :user_id, unique: true, where: "closed_at IS NULL", name: "index_beacons_on_user_id_while_open"
      t.index :user_id
      t.index :squad_code, where: "closed_at IS NULL"
      t.index :expires_at
    end

    create_table :beacon_fleets, id: :uuid do |t|
      t.references :beacon, type: :uuid, null: false, foreign_key: {on_delete: :cascade}, index: false
      t.references :fleet, type: :uuid, null: false, foreign_key: {on_delete: :cascade}

      t.timestamps

      t.index %i[beacon_id fleet_id], unique: true
    end

    create_table :beacon_responses, id: :uuid do |t|
      t.references :beacon, type: :uuid, null: false, foreign_key: {on_delete: :cascade}, index: false
      t.references :user, type: :uuid, null: false, foreign_key: true
      t.string :state, null: false, default: "coming"

      t.timestamps

      t.index %i[beacon_id user_id], unique: true
    end
  end
end
