# frozen_string_literal: true

module Api
  module V1
    class FleetAwardsController < ::Api::BaseController
      include FleetAwardsFeature

      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "fleet", "fleet:read" },
        unless: :user_signed_in?,
        only: %i[index catalogue]
      before_action -> { doorkeeper_authorize! "fleet", "fleet:write" },
        unless: :user_signed_in?,
        only: %i[create update destroy move adopt]

      before_action :set_fleet
      before_action :check_fleet_awards_feature
      before_action :set_fleet_award, only: %i[update destroy move]

      def index
        authorize! with: FleetAwardPolicy, context: {fleet: @fleet}

        @fleet_awards = @fleet.fleet_awards.ordered.with_attached_icon
      end

      def create
        @fleet_award = @fleet.fleet_awards.new(authorized(params, as: :create, with: FleetAwardPolicy))

        authorize! @fleet_award, context: {fleet: @fleet}

        if @fleet_award.save
          render :show, status: :created
        else
          render json: ValidationError.new("fleet_awards.create", errors: @fleet_award.errors), status: :bad_request
        end
      end

      def update
        authorize! @fleet_award, context: {fleet: @fleet}

        if @fleet_award.update(authorized(params, with: FleetAwardPolicy))
          render :show
        else
          render json: ValidationError.new("fleet_awards.update", errors: @fleet_award.errors), status: :bad_request
        end
      end

      def destroy
        authorize! @fleet_award, context: {fleet: @fleet}

        return head :no_content if @fleet_award.destroy

        render json: ValidationError.new("fleet_awards.destroy", errors: @fleet_award.errors), status: :bad_request
      end

      # The position is within the award's own list: its kind, or its track.
      def move
        authorize! @fleet_award, context: {fleet: @fleet}

        @fleet_award.move_to!(params.require(:position).to_i)

        head :no_content
      end

      def catalogue
        authorize! with: FleetAwardPolicy, context: {fleet: @fleet}

        @adopted_keys = @fleet.fleet_awards.where.not(catalogue_key: nil).pluck(:catalogue_key).to_set +
          @fleet.fleet_award_tracks.where.not(catalogue_key: nil).pluck(:catalogue_key)
      end

      def adopt
        authorize! with: FleetAwardPolicy, context: {fleet: @fleet}

        keys = Array(params.require(:keys))
        unknown = keys - ::FleetAwardCatalogue.keys

        if unknown.any?
          errors = ActiveModel::Errors.new(FleetAward.new)
          errors.add(:catalogue_key, :inclusion)
          return render json: ValidationError.new("fleet_awards.adopt", errors:), status: :bad_request
        end

        ::FleetAwardCatalogue.adopt!(@fleet, keys)

        @fleet_awards = @fleet.fleet_awards.ordered.with_attached_icon
        render :index
      end

      private def set_fleet
        @fleet = authorized_scope(Fleet.all).find_by!(slug: params[:fleet_slug])
        authorize! @fleet, to: :show?
      end

      private def set_fleet_award
        @fleet_award = @fleet.fleet_awards.find(params[:id])
      end
    end
  end
end
