# frozen_string_literal: true

module Api
  module V1
    # The owner's loadouts for the model of a ship in their hangar, and which
    # one that ship flies.
    class VehicleLoadoutsController < ::Api::BaseController
      include CraftableComponentsConcern
      include LoadoutEndpoints

      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "hangar", "hangar:read" },
        unless: -> { warden.authenticate?(scope: :user) },
        only: %i[index show slots problems]
      before_action -> { doorkeeper_authorize! "hangar", "hangar:write" },
        unless: -> { warden.authenticate?(scope: :user) },
        except: %i[index show slots problems]

      before_action :set_vehicle
      before_action :set_vehicle_loadout, only: %i[show update destroy activate deactivate slots problems]

      def index
        authorize! with: VehicleLoadoutPolicy

        flown, others = @vehicle.loadouts.includes(VehicleLoadout::PAINT_PRELOAD, items: :blueprint).order(name: :asc)
          .partition { |loadout| loadout.id == @vehicle.active_loadout_id }
        @vehicle_loadouts = flown + others
      end

      def create
        authorize! with: VehicleLoadoutPolicy

        save_new_loadout(@vehicle.model_id)
      end

      def activate
        return if @vehicle.update(active_loadout: @vehicle_loadout)

        render json: ValidationError.new("vehicle_loadout.activate", errors: @vehicle.errors),
          status: :bad_request
      end

      # Back to the parts the ship comes with. Asked for a loadout it does not
      # fly, the ship keeps the one it does.
      def deactivate
        return unless @vehicle_loadout.flown?(@vehicle)
        return if @vehicle.update(active_loadout: nil)

        render json: ValidationError.new("vehicle_loadout.deactivate", errors: @vehicle.errors),
          status: :bad_request
      end

      private def set_vehicle
        @vehicle = current_resource_owner.vehicles.find_by_id_or_serial!(params[:vehicle_id])
      end

      private def set_vehicle_loadout
        @vehicle_loadout = @vehicle.flyable_loadouts.find(params[:id])
        authorize! @vehicle_loadout
      end
    end
  end
end
