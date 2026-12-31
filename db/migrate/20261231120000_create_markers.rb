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

      t.timestamps

      t.index :squad_code, where: "squad_code IS NOT NULL"
    end
  end
end
