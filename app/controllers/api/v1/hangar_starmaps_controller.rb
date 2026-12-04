# frozen_string_literal: true

module Api
  module V1
    # Where the owner's ships are and where the game sync last saw the player,
    # for the starmap. Owner-only.
    class HangarStarmapsController < ::Api::BaseController
      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "hangar", "hangar:read" },
        unless: -> { warden.authenticate?(scope: :user) }

      def show
        authorize! with: ::HangarPolicy

        @vehicles = current_resource_owner.vehicles.purchased
          .where.not(location_id: nil)
          .includes(:model, :linked_location)
          .order(:created_at)
        @game_state = current_resource_owner.game_state
        @paths = paths_for([*@vehicles.map(&:linked_location), @game_state&.last_location].compact)
      end

      # Each place with the places it lies in, nearest first, so the map can
      # show it on whatever it draws of them.
      private def paths_for(locations)
        locations.uniq.to_h { |location| [location.id, [location, *location.ancestors].map(&:id)] }
      end
    end
  end
end
