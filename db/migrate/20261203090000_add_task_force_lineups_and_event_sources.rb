# frozen_string_literal: true

class AddTaskForceLineupsAndEventSources < ActiveRecord::Migration[8.1]
  def change
    add_reference :mission_teams, :fleet_task_force,
      type: :uuid,
      foreign_key: {on_delete: :cascade},
      index: {unique: true}

    remove_check_constraint :mission_teams,
      "num_nonnulls(mission_id, fleet_squadron_flight_id) = 1",
      name: "mission_teams_one_owner"

    add_check_constraint :mission_teams,
      "num_nonnulls(mission_id, fleet_squadron_flight_id, fleet_task_force_id) = 1",
      name: "mission_teams_one_owner"

    add_reference :mission_teams, :source_task_force,
      type: :uuid,
      foreign_key: {to_table: :fleet_task_forces, on_delete: :nullify},
      index: true

    add_reference :fleet_event_teams, :source_task_force,
      type: :uuid,
      foreign_key: {to_table: :fleet_task_forces, on_delete: :nullify},
      index: true

    add_reference :fleet_event_ships, :vehicle,
      type: :uuid,
      foreign_key: {on_delete: :nullify},
      index: true

    add_column :fleet_events, :task_force_owners_attend, :boolean, null: false, default: true
  end
end
