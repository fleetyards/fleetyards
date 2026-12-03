# frozen_string_literal: true

# The fleet and Task Force a Task Force lineup's ships and seats hang off, for
# the controllers that reuse the template editor's actions. A lineup answers
# to the Task Force switch rather than to the template builder and its
# subscription, and only officers who manage Task Forces edit it.
module FleetTaskForceLineupScoped
  extend ActiveSupport::Concern
  include FleetTaskForceScoped

  included do
    skip_before_action :check_fleet_mission_builder_feature
    skip_before_action :require_events_subscription
  end

  private def load_task_force!
    set_fleet
    return check_fleet_task_forces_feature unless feature_enabled?("fleet_task_forces", @fleet)

    @fleet_task_force = @fleet.fleet_task_forces.find_by!(slug: params[:fleet_task_force_slug])
    @team = @fleet_task_force.team
  end

  private def authorize_task_force!
    authorize! @fleet_task_force, with: FleetTaskForcePolicy, to: :update?, context: {fleet: @fleet}
  end

  private def task_force_slots
    MissionSlot.where(slottable: @team)
      .or(MissionSlot.where(slottable_type: "MissionShip", slottable_id: @team.mission_ships.select(:id)))
  end
end
