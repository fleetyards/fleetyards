# frozen_string_literal: true

json.items do
  json.array! @fleet_task_forces, partial: "api/v1/fleet_task_forces/fleet_task_force", as: :fleet_task_force,
    locals: {last_fielded_at: @last_fielded_at}
end
