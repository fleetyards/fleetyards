# frozen_string_literal: true

module Api
  module V1
    # Where the owner's ships are and where the game sync last saw the player,
    # for the starmap. Owner-only.
    class HangarStarmapsController < ::Api::BaseController
      LOCATION_PRELOADS = %i[parent build last_build].freeze
      MODEL_PRELOADS = {angled_view_colored_attachment: :blob, angled_view_attachment: :blob}.freeze

      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "hangar", "hangar:read" },
        unless: -> { warden.authenticate?(scope: :user) }

      def show
        authorize! with: ::HangarPolicy

        @vehicles = current_resource_owner.vehicles.purchased
          .where.not(location_id: nil)
          .includes(model: MODEL_PRELOADS, linked_location: LOCATION_PRELOADS)
          .order(:created_at)
        @game_state = UserGameState.includes(last_location: LOCATION_PRELOADS).find_by(user: current_resource_owner) if last_seen_visible?
        @paths = paths_for([*@vehicles.map(&:linked_location), @game_state&.last_location].compact)
      end

      # Where the player got out is the game sync's to read back, as the
      # wallet and contract are: a client with hangar access alone does not
      # see it.
      private def last_seen_visible?
        warden.authenticate?(scope: :user) || doorkeeper_token.includes_scope?("game:write")
      end

      # Each place with the places it lies in, nearest first, so the map can
      # show it on whatever it draws of them. One query per level up rather
      # than one per place and level.
      private def paths_for(locations)
        known = locations.index_by(&:id)
        parent_ids = locations.map(&:parent_id)

        loop do
          missing = parent_ids.compact.uniq - known.keys
          break if missing.empty?

          found = Location.where(id: missing).to_a
          break if found.empty?

          found.each { |location| known[location.id] = location }
          parent_ids = found.map(&:parent_id)
        end

        locations.uniq.to_h { |location| [location.id, chain(location, known)] }
      end

      private def chain(location, known)
        ids = []
        current = location

        while current && ids.exclude?(current.id)
          ids << current.id
          current = known[current.parent_id]
        end

        ids
      end
    end
  end
end
