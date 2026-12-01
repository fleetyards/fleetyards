# frozen_string_literal: true

module Api
  module V1
    class FleetAwardTracksController < ::Api::BaseController
      include FleetAwardsFeature

      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "fleet", "fleet:read" },
        unless: :user_signed_in?,
        only: %i[index]
      before_action -> { doorkeeper_authorize! "fleet", "fleet:write" },
        unless: :user_signed_in?,
        only: %i[create update destroy move]

      before_action :set_fleet
      before_action :check_fleet_awards_feature
      before_action :set_fleet_award_track, only: %i[update destroy move]

      def index
        authorize! with: FleetAwardTrackPolicy, context: {fleet: @fleet}

        @fleet_award_tracks = @fleet.fleet_award_tracks
      end

      def create
        @fleet_award_track = @fleet.fleet_award_tracks.new(fleet_award_track_params)

        authorize! @fleet_award_track, context: {fleet: @fleet}

        if @fleet_award_track.save
          render :show, status: :created
        else
          render json: ValidationError.new("fleet_award_tracks.create", errors: @fleet_award_track.errors), status: :bad_request
        end
      end

      def update
        authorize! @fleet_award_track, context: {fleet: @fleet}

        if @fleet_award_track.update(fleet_award_track_params)
          render :show
        else
          render json: ValidationError.new("fleet_award_tracks.update", errors: @fleet_award_track.errors), status: :bad_request
        end
      end

      # Takes its ranks with it.
      def destroy
        authorize! @fleet_award_track, context: {fleet: @fleet}

        return head :no_content if @fleet_award_track.destroy

        render json: ValidationError.new("fleet_award_tracks.destroy", errors: @fleet_award_track.errors), status: :bad_request
      end

      def move
        authorize! @fleet_award_track, context: {fleet: @fleet}

        @fleet_award_track.move_to!(params.require(:position).to_i)

        head :no_content
      end

      private def fleet_award_track_params
        authorized(params, with: FleetAwardTrackPolicy)
      end

      private def set_fleet
        @fleet = authorized_scope(Fleet.all).find_by!(slug: params[:fleet_slug])
        authorize! @fleet, to: :show?
      end

      private def set_fleet_award_track
        @fleet_award_track = @fleet.fleet_award_tracks.find(params[:id])
      end
    end
  end
end
