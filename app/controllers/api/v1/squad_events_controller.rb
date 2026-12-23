# frozen_string_literal: true

module Api
  module V1
    # The events whose squads the player may join, and joining one. The overlay
    # asks this while the game runs, so it answers to the squads' own scope.
    class SquadEventsController < ::Api::BaseController
      include FleetSubscriptionConcern

      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "game:live" }, if: -> { doorkeeper_token.present? || !user_signed_in? }

      def index
        authorize! to: :show?, with: ::SquadPolicy

        @squad_events = squad_events
        @left_keys = @squad_events.map(&:key).select { |key| ::Squad.left_event?(key, current_resource_owner.id) }
      end

      # An event that is not open yet, is over, or that the player is not
      # confirmed for gets the same 404 as one that does not exist.
      def join
        authorize! to: :join?, with: ::SquadPolicy

        squad_event = squad_events.select(&:open?).rfind { |entry| entry.id == params[:id] }
        return not_found if squad_event.nil?

        @squad = ::Squad.join_event(squad_event, current_resource_owner)
      end

      private def squad_events
        ::SquadEvent.for(current_resource_owner).select do |entry|
          events_available?(entry.fleet) && allowed_to?(:show?, entry.event, with: FleetEventPolicy)
        end
      end

      private def events_available?(fleet)
        return false unless feature_enabled?("fleet_mission_builder", fleet)

        !(Subscriptions::PREMIUM_FEATURES.include?(:events) && fleet_subscription_missing?(fleet))
      end
    end
  end
end
