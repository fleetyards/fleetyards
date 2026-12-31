# frozen_string_literal: true

class CreateMarkers < ActiveRecord::Migration[8.1]
  def change
    create_table :markers, id: :uuid do |t|
      t.references :user, type: :uuid, null: false, foreign_key: true
      t.references :location, type: :uuid, foreign_key: {on_delete: :nullify}
      t.string :name, null: false
      t.string :note, null: false, default: ""
      t.string :kind, null: false
      t.string :near
      t.string :ship
      t.boolean :received, null: false, default: false
      t.jsonb :position, null: false
      t.string :squad_code
      t.boolean :friends, null: false, default: false

      t.timestamps

      t.index :squad_code, where: "squad_code IS NOT NULL"
    end

    create_table :marker_fleets, id: :uuid do |t|
      t.references :marker, type: :uuid, null: false, foreign_key: {on_delete: :cascade}, index: false
      t.references :fleet, type: :uuid, null: false, foreign_key: {on_delete: :cascade}

      t.timestamps

      t.index %i[marker_id fleet_id], unique: true
    end
  end
end
