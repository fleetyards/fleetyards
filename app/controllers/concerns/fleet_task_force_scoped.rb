# frozen_string_literal: true

# The fleet every Task Force endpoint resolves, and the switch in front of it.
module FleetTaskForceScoped
  extend ActiveSupport::Concern

  VEHICLE_PRELOADS = [
    {vehicle: [:model, {user: User::AVATAR_PRELOADS}]},
    {requested_by: :user}
  ].freeze

  TASK_FORCE_PRELOADS = [
    {home_location: [{parent: {parent: {parent: :parent}}}, {system: :parent}]},
    {fleet_task_force_vehicles: VEHICLE_PRELOADS}
  ].freeze

  private def set_fleet
    @fleet = authorized_scope(Fleet.all).find_by!(slug: params[:fleet_slug])

    authorize! @fleet, to: :show?
  end

  private def check_fleet_task_forces_feature
    return if feature_enabled?("fleet_task_forces", @fleet)

    render json: {code: "forbidden", message: "This feature is not available"}, status: :forbidden
  end
end
