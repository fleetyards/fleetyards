# frozen_string_literal: true

class CreateFleetTaskForces < ActiveRecord::Migration[8.1]
  def change
    create_table :fleet_task_forces, id: :uuid do |t|
      t.references :fleet, type: :uuid, null: false, index: false,
        foreign_key: {on_delete: :cascade}
      t.string :name, null: false
      t.string :slug, null: false
      t.text :short_description
      t.text :description
      t.references :home_location, type: :uuid, null: true, index: true,
        foreign_key: {to_table: :locations, on_delete: :nullify}
      # Byte order, because a lexorank is compared character by character.
      t.text :rank, null: false, collation: "C"
      t.timestamps
    end

    add_index :fleet_task_forces, "fleet_id, lower((name)::text)",
      unique: true, name: "index_fleet_task_forces_on_fleet_id_and_lower_name"
    add_index :fleet_task_forces, %i[fleet_id slug], unique: true
    add_index :fleet_task_forces, %i[fleet_id rank], unique: true

    create_table :fleet_task_force_vehicles, id: :uuid do |t|
      t.references :fleet_task_force, type: :uuid, null: false, index: true,
        foreign_key: {on_delete: :cascade}
      t.references :fleet, type: :uuid, null: false, index: false,
        foreign_key: {on_delete: :cascade}
      t.references :vehicle, type: :uuid, null: false, index: true,
        foreign_key: {on_delete: :cascade}
      t.references :requested_by, type: :uuid, null: true, index: true,
        foreign_key: {to_table: :fleet_memberships, on_delete: :nullify}
      t.string :status, null: false, default: "requested"
      t.datetime :accepted_at
      t.timestamps
    end

    # A ship is stationed with one Task Force of a fleet at a time, and an
    # officer cannot ask for a ship another Task Force already holds.
    add_index :fleet_task_force_vehicles, %i[fleet_id vehicle_id], unique: true
  end
end
