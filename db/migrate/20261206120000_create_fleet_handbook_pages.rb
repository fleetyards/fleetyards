# frozen_string_literal: true

class CreateFleetHandbookPages < ActiveRecord::Migration[8.1]
  def change
    create_table :fleet_handbook_pages, id: :uuid do |t|
      t.references :fleet, type: :uuid, null: false, foreign_key: {on_delete: :cascade}, index: false
      t.references :author, type: :uuid, foreign_key: {to_table: :users, on_delete: :nullify}
      t.string :title, null: false
      t.text :body
      t.text :rank, null: false, collation: "C"
      t.references :min_fleet_role, type: :uuid, foreign_key: {to_table: :fleet_roles}
      t.references :min_fleet_award, type: :uuid, foreign_key: {to_table: :fleet_awards}
      t.timestamps
    end

    add_index :fleet_handbook_pages, %i[fleet_id rank], unique: true
    add_check_constraint :fleet_handbook_pages,
      "min_fleet_role_id IS NULL OR min_fleet_award_id IS NULL",
      name: "fleet_handbook_pages_one_restriction"
  end
end
