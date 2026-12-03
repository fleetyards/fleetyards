# frozen_string_literal: true

module Api
  module V1
    class FleetTaskForcesController < ::Api::BaseController
      include FleetTaskForceScoped
      include SquadronVisibilityConcern
      include FleetEventScoped

      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "fleet", "fleet:read" },
        unless: :user_signed_in?,
        only: %i[index show]
      before_action -> { doorkeeper_authorize! "fleet", "fleet:write" },
        unless: :user_signed_in?,
        only: %i[create update destroy move]

      before_action :set_fleet
      before_action :check_fleet_task_forces_feature
      before_action :set_fleet_task_force, only: %i[show update destroy move]

      def index
        authorize! with: FleetTaskForcePolicy, context: {fleet: @fleet}

        @fleet_task_forces = @fleet.fleet_task_forces.includes(TASK_FORCE_PRELOADS)
        @last_fielded_at = last_fielded_at(@fleet_task_forces)
      end

      def show
        authorize! @fleet_task_force, context: {fleet: @fleet}

        # A hangar's bulk delete or a model entering the game changes what
        # the lineup should hold without touching the stationed rows.
        if @fleet_task_force.lineup_stale?
          @fleet_task_force.sync_lineup!
          @fleet_task_force.reload
        end

        @last_fielded_at = last_fielded_at([@fleet_task_force])
        @deployments = deployments
      end

      def create
        @fleet_task_force = @fleet.fleet_task_forces.new(fleet_task_force_params)

        authorize! @fleet_task_force, context: {fleet: @fleet}

        if @fleet_task_force.save
          @deployments = FleetEvent.none
          render :show, status: :created
        else
          render json: ValidationError.new("fleet_task_forces.create", errors: @fleet_task_force.errors), status: :bad_request
        end
      end

      def update
        authorize! @fleet_task_force, context: {fleet: @fleet}

        if @fleet_task_force.update(fleet_task_force_params)
          @last_fielded_at = last_fielded_at([@fleet_task_force])
          @deployments = deployments
          render :show
        else
          render json: ValidationError.new("fleet_task_forces.update", errors: @fleet_task_force.errors), status: :bad_request
        end
      end

      def destroy
        authorize! @fleet_task_force, context: {fleet: @fleet}

        return head :no_content if @fleet_task_force.destroy

        render json: ValidationError.new("fleet_task_forces.destroy", errors: @fleet_task_force.errors), status: :bad_request
      end

      def move
        authorize! @fleet_task_force, context: {fleet: @fleet}

        @fleet_task_force.move_to!(params.require(:position).to_i)

        head :no_content
      end

      private def last_fielded_at(task_forces)
        vehicle_ids = task_forces.flat_map { |task_force| task_force.fleet_task_force_vehicles.map(&:vehicle_id) }

        FleetTaskForces::Fielding.last_fielded_at(@fleet, vehicle_ids)
      end

      # Only the ops the viewer can open themselves.
      private def deployments
        return FleetEvent.none unless allowed_to?(:index?, with: FleetEventPolicy, context: {fleet: @fleet})

        FleetTaskForces::Fielding.deployments(@fleet_task_force, reachable_fleet_events(@fleet.fleet_events.where(archived_at: nil)))
      end

      private def fleet_task_force_params
        authorized(params.transform_keys(&:underscore), with: FleetTaskForcePolicy)
      end

      private def set_fleet_task_force
        @fleet_task_force = @fleet.fleet_task_forces
          .includes(*TASK_FORCE_PRELOADS, mission_team: MissionTeams::Copier::TEAM_PRELOADS)
          .find_by!(slug: params[:slug])
      end
    end
  end
end
