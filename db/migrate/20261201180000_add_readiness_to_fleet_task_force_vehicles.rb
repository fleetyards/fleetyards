# frozen_string_literal: true

class AddReadinessToFleetTaskForceVehicles < ActiveRecord::Migration[8.1]
  def change
    add_column :fleet_task_force_vehicles, :readiness, :string, null: false, default: "ready"
  end
end
