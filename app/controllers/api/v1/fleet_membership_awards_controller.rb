# frozen_string_literal: true

module Api
  module V1
    class FleetMembershipAwardsController < ::Api::BaseController
      include FleetAwardsFeature

      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "fleet", "fleet:read" },
        unless: :user_signed_in?,
        only: %i[index]
      before_action -> { doorkeeper_authorize! "fleet", "fleet:write" },
        unless: :user_signed_in?,
        only: %i[create destroy]

      before_action :set_fleet
      before_action :check_fleet_awards_feature
      before_action :set_member

      # Current ones first, then what has lapsed; within each, newest first.
      def index
        authorize! with: FleetMembershipAwardPolicy, context: {fleet: @fleet}

        @fleet_membership_awards = @member.fleet_membership_awards
          .includes(:awarded_by, fleet_award: {icon_attachment: :blob})
          .order(Arel.sql("expires_at IS NOT NULL AND expires_at <= now()"), awarded_at: :desc)
      end

      def create
        authorize! FleetMembershipAward, context: {fleet: @fleet}

        attributes = authorized(params, with: FleetMembershipAwardPolicy)
        award = @fleet.fleet_awards.find(attributes.require(:award_id))

        @fleet_membership_award = FleetMembershipAward.grant!(
          membership: @member,
          award:,
          awarded_by: current_resource_owner,
          note: attributes[:note],
          expires_at: attributes[:expires_at]
        )

        render :show, status: :created
      rescue ActiveRecord::RecordInvalid => e
        render json: ValidationError.new("fleet_membership_awards.create", errors: e.record.errors), status: :bad_request
      end

      def destroy
        authorize! FleetMembershipAward, context: {fleet: @fleet}

        @member.fleet_membership_awards.find(params[:id]).destroy!

        head :no_content
      end

      private def set_fleet
        @fleet = authorized_scope(Fleet.all).find_by!(slug: params[:fleet_slug])
        authorize! @fleet, to: :show?
      end

      private def set_member
        @member = @fleet.fleet_memberships.kept
          .joins(:user)
          .find_by!(users: {normalized_username: params[:fleet_member_username].to_s.downcase})
      end
    end
  end
end
