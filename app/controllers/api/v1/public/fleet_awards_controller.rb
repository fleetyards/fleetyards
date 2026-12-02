# frozen_string_literal: true

module Api
  module V1
    module Public
      # The awards a fleet hands out, for somebody outside it: what they are
      # and how many members hold each now. Never who -- the roster has no
      # public form, and an award list with names would be one.
      class FleetAwardsController < ::Api::PublicBaseController
        self.resource_owner_scopes = FLEET_READER_SCOPES

        before_action :set_fleet

        rescue_from ActiveRecord::RecordNotFound, ActionPolicy::Unauthorized do |_exception|
          not_found(I18n.t("messages.record_not_found.fleet", slug: params[:fleet_slug]))
        end

        def index
          @fleet_awards = @fleet.fleet_awards.ordered.with_attached_icon
          @holder_counts = FleetMembershipAward.current
            .joins(:fleet_membership)
            .merge(FleetMembership.kept.accepted)
            .where(fleet_award_id: @fleet_awards.select(:id))
            .group(:fleet_award_id)
            .distinct
            .count(:fleet_membership_id)
          @tracks = @fleet.fleet_award_tracks.to_a
        end

        private def set_fleet
          @fleet = Fleet.kept.find_by!(slug: params[:fleet_slug])

          authorize! @fleet, to: :show_awards?, with: ::Public::FleetPolicy

          raise ActiveRecord::RecordNotFound unless feature_enabled?("fleet_awards", @fleet)
        end
      end
    end
  end
end
