# frozen_string_literal: true

module Api
  module V1
    # The fittings the game ships on a model, the same for everybody.
    class SystemLoadoutsController < ::Api::BaseController
      include CraftableComponentsConcern

      skip_verify_authorized

      before_action :authenticate_user!, only: []
      before_action :set_system_loadout, only: %i[slots problems]

      def index
        @system_loadouts = system_loadouts.offered.includes(VehicleLoadout::PAINT_PRELOAD, items: :blueprint).order(:name)
        @contracts = VehicleLoadout.contracts_for(@system_loadouts)
      end

      def slots
        @loadout_slots = @system_loadout.slots
      end

      # What a player's own copy could not keep, as only the game fits it.
      def problems
        @item_problems = @system_loadout.item_problems
        @item_names = VehicleLoadout.item_names(@item_problems)
      end

      # One the game dropped can still be read, for the ships that fly it.
      private def set_system_loadout
        @system_loadout = system_loadouts.find(params[:id])
      end

      private def system_loadouts
        VehicleLoadout.system.where(model: Model.visible.active.find_by!(slug: params[:model_slug].to_s.downcase))
      end
    end
  end
end
