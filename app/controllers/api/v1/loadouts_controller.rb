# frozen_string_literal: true

module Api
  module V1
    # The signed-in player's loadouts, kept per ship model whether or not a
    # ship of it is in their hangar.
    class LoadoutsController < ::Api::BaseController
      include CraftableComponentsConcern
      include LoadoutEndpoints

      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "hangar", "hangar:read" },
        unless: -> { warden.authenticate?(scope: :user) },
        only: %i[index show slots problems]
      before_action -> { doorkeeper_authorize! "hangar", "hangar:write" },
        unless: -> { warden.authenticate?(scope: :user) },
        except: %i[index show slots problems]

      before_action :set_vehicle_loadout, only: %i[show update destroy slots problems]

      def index
        authorize! with: VehicleLoadoutPolicy

        @vehicle_loadouts = authorized_scope(VehicleLoadout.all, with: VehicleLoadoutPolicy)
          .includes(:flying_vehicles, VehicleLoadout::PAINT_PRELOAD, items: :blueprint).order(:name)
        @vehicle_loadouts = @vehicle_loadouts.where(model_id: params[:model_id]) if params[:model_id].present?
      end

      def create
        authorize! with: VehicleLoadoutPolicy

        save_new_loadout(params[:model_id])
      end

      private def set_vehicle_loadout
        @vehicle_loadout = authorized_scope(VehicleLoadout.all, with: VehicleLoadoutPolicy).find(params[:id])
        authorize! @vehicle_loadout
      end
    end
  end
end
