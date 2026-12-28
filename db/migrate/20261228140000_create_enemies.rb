# frozen_string_literal: true

class CreateEnemies < ActiveRecord::Migration[8.1]
  def change
    create_table :enemies, id: :uuid do |t|
      t.references :user, type: :uuid, null: false, foreign_key: true, index: false
      t.string :name, null: false
      t.string :note, null: false, default: ""
      t.datetime :added_at, null: false

      t.timestamps

      t.index "user_id, lower(name)", unique: true, name: "index_enemies_on_user_id_and_lower_name"
    end
  end
end
