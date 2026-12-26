# frozen_string_literal: true

module Api
  module V1
    # The overlay's upload of what it read from the game's telemetry. Only an
    # OAuth client can call it: the scopes are what the player agreed to share.
    class HangarGameSyncsController < ::Api::BaseController
      LOCATION = [:id, :display_name, :armistice_zone, {hierarchy: %i[id display_name], jurisdiction: %i[id display_name]}].freeze

      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "game:write" }

      def create
        authorize! to: :update?, with: ::HangarPolicy

        @result = ::GameSync::Importer.new(
          user: current_resource_owner,
          channel: sync_params[:channel],
          game_version: sync_params[:game_version],
          client: sync_params[:client]&.to_h,
          wallet_allowed: doorkeeper_token.includes_scope?("game:wallet"),
          contract_allowed: doorkeeper_token.includes_scope?("game:contract")
        ).call(
          sessions: sync_params.fetch(:sessions, []).map(&:to_h),
          wallet: sync_params[:wallet]&.to_h,
          contract: sync_params[:contract]&.to_h,
          contract_given: params.key?(:contract)
        )
      end

      def destroy
        authorize! to: :update?, with: ::HangarPolicy

        ::GameSync::Eraser.new(current_resource_owner).call

        head :no_content
      end

      private def sync_params
        params.permit(
          :game_version, :channel,
          client: %i[name version],
          sessions: [
            :id, :class_name, :name, :manufacturer, :vehicle_type, :vehicle_id, :crew_role,
            :game_version, :channel, :started_at, :ended_at,
            {start_location: LOCATION, end_location: LOCATION, left_at: LOCATION,
             quantum_jumps: [:at, {destination: %i[id display_name]}]}
          ],
          wallet: %i[uec_balance at],
          contract: %i[contract_id title giver_name current_objective objectives_completed objectives_total ends_at at]
        )
      end
    end
  end
end
