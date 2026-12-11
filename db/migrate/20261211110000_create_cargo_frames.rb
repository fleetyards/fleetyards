# frozen_string_literal: true

class CreateCargoFrames < ActiveRecord::Migration[8.1]
  def change
    add_column :components, :cargo_frame, :string
    add_column :component_builds, :cargo_frame, :string

    create_table :cargo_frames, id: :uuid do |t|
      t.string :sc_key, null: false
      t.string :item_views_digest
      t.jsonb :item_view_md5s, null: false, default: {}
      t.timestamps
    end
    add_index :cargo_frames, :sc_key, unique: true
  end
end
