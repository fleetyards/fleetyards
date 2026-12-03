# frozen_string_literal: true

json.partial! "api/v1/fleet_task_forces/fleet_task_force",
  fleet_task_force: @fleet_task_force,
  last_fielded_at: @last_fielded_at,
  lineup: true,
  deployments: @deployments
