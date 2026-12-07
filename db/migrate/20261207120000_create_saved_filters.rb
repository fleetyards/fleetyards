# frozen_string_literal: true

class CreateSavedFilters < ActiveRecord::Migration[8.1]
  def change
    create_table :saved_filters, id: :uuid do |t|
      t.references :user, type: :uuid, null: false, foreign_key: true, index: false
      t.string :path, null: false
      t.string :name, null: false
      t.string :query, null: false, default: ""

      t.timestamps

      t.index [:user_id, :path, :name], unique: true
    end
  end
end
