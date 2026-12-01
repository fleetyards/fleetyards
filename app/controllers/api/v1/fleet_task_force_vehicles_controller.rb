# frozen_string_literal: true

module Api
  module V1
    # A Task Force's ships. A member sanctioning their own ship stations it at
    # once; an officer naming somebody else's ship asks the owner for it.
    class FleetTaskForceVehiclesController < ::Api::BaseController
      include FleetTaskForceScoped

      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "fleet", "fleet:write" },
        unless: :user_signed_in?,
        only: %i[create accept destroy]

      before_action :set_fleet
      before_action :check_fleet_task_forces_feature
      before_action :set_fleet_task_force
      before_action :set_task_force_vehicle, only: %i[accept destroy]

      def create
        vehicle = Vehicle.find(params[:vehicleId] || params.require(:vehicle_id))
        own = vehicle.user_id == current_resource_owner.id

        @task_force_vehicle = @fleet_task_force.fleet_task_force_vehicles.new(
          vehicle:,
          status: own ? "accepted" : "requested",
          requested_by: own ? nil : viewer_membership
        )

        authorize! @task_force_vehicle, context: {fleet: @fleet}

        if @task_force_vehicle.save
          render :show, status: :created
        else
          render json: ValidationError.new("fleet_task_force_vehicles.create", errors: @task_force_vehicle.errors), status: :bad_request
        end
      end

      def accept
        authorize! @task_force_vehicle, context: {fleet: @fleet}

        @task_force_vehicle.accept!

        render :show
      rescue ActiveRecord::RecordInvalid => e
        render json: ValidationError.new("fleet_task_force_vehicles.accept", errors: e.record.errors), status: :bad_request
      end

      def destroy
        authorize! @task_force_vehicle, context: {fleet: @fleet}

        @task_force_vehicle.destroy!

        head :no_content
      end

      private def viewer_membership
        @fleet.fleet_memberships.kept.find_by(user: current_resource_owner)
      end

      private def set_fleet_task_force
        @fleet_task_force = @fleet.fleet_task_forces.find_by!(slug: params[:fleet_task_force_slug])
      end

      private def set_task_force_vehicle
        @task_force_vehicle = @fleet_task_force.fleet_task_force_vehicles.includes(VEHICLE_PRELOADS).find(params[:id])
      end
    end
  end
end
