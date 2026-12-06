# frozen_string_literal: true

module Api
  module V1
    class FleetHandbookPagesController < ::Api::BaseController
      include FleetHandbookFeature

      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "fleet", "fleet:read" },
        unless: :user_signed_in?,
        only: %i[index show]
      before_action -> { doorkeeper_authorize! "fleet", "fleet:write" },
        unless: :user_signed_in?,
        only: %i[create update destroy move]

      before_action :set_fleet
      before_action :check_fleet_handbook_feature
      before_action :set_fleet_handbook_page, only: %i[show update destroy move]

      def index
        authorize! with: FleetHandbookPagePolicy, context: {fleet: @fleet}

        @fleet_handbook_pages = ::FleetHandbookPage.readable_by(
          current_fleet_membership,
          @fleet.fleet_handbook_pages.includes(:min_fleet_role, min_fleet_award: :fleet_award_track)
        )
      end

      def show
        authorize! @fleet_handbook_page, context: {fleet: @fleet}
      end

      def create
        @fleet_handbook_page = @fleet.fleet_handbook_pages.new(fleet_handbook_page_params)
        @fleet_handbook_page.author = current_resource_owner

        authorize! @fleet_handbook_page, context: {fleet: @fleet}

        if @fleet_handbook_page.save
          render :show, status: :created
        else
          render json: ValidationError.new("fleet_handbook_pages.create", errors: @fleet_handbook_page.errors),
            status: :bad_request
        end
      end

      def update
        authorize! @fleet_handbook_page, context: {fleet: @fleet}

        if @fleet_handbook_page.update(fleet_handbook_page_params)
          render :show
        else
          render json: ValidationError.new("fleet_handbook_pages.update", errors: @fleet_handbook_page.errors),
            status: :bad_request
        end
      end

      def destroy
        authorize! @fleet_handbook_page, context: {fleet: @fleet}

        return head :no_content if @fleet_handbook_page.destroy

        render json: ValidationError.new("fleet_handbook_pages.destroy", errors: @fleet_handbook_page.errors),
          status: :bad_request
      end

      def move
        authorize! @fleet_handbook_page, context: {fleet: @fleet}

        return head :no_content if @fleet_handbook_page.move_to!(params.require(:position).to_i)

        render json: ValidationError.new("fleet_handbook_pages.move", errors: @fleet_handbook_page.errors),
          status: :bad_request
      end

      private def fleet_handbook_page_params
        authorized(params, with: FleetHandbookPagePolicy)
      end

      private def current_fleet_membership
        return @current_fleet_membership if defined?(@current_fleet_membership)

        @current_fleet_membership = @fleet.fleet_memberships.kept.accepted.find_by(user: current_resource_owner)
      end

      private def set_fleet
        @fleet = authorized_scope(Fleet.all).find_by!(slug: params[:fleet_slug])
        authorize! @fleet, to: :show?
      end

      # A page the reader may not see answers like one that does not exist, so
      # its title never leaks through a link.
      private def set_fleet_handbook_page
        @fleet_handbook_page = @fleet.fleet_handbook_pages
          .includes(:min_fleet_role, min_fleet_award: :fleet_award_track)
          .find(params[:id])

        raise ActiveRecord::RecordNotFound unless @fleet_handbook_page.readable_by?(current_fleet_membership)
      end
    end
  end
end
