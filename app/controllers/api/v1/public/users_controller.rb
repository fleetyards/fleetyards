# frozen_string_literal: true

module Api
  module V1
    module Public
      class UsersController < ::Api::PublicBaseController
        # The card opens on the friends-only hangar switch, and presence on
        # friendship, so a token reads as its owner only with hangar:read.
        self.resource_owner_scopes = HANGAR_READER_SCOPES

        include HangarShareTokenConcern

        before_action :set_user

        def show
          @show_presence = presence_visible?
          @fleet_awards = public_fleet_awards
        end

        # Only where both agreed: the fleet shares its awards, and the member
        # shows theirs. Either alone would reveal a membership the roster keeps
        # private.
        private def public_fleet_awards
          return unless @user.public_fleet_awards?

          memberships = ::FleetMembership.kept.accepted
            .joins(:fleet).merge(::Fleet.kept.where(public_awards: true))
            .where(user_id: @user.id)
            .includes(fleet: {logo_attachment: :blob}, fleet_membership_awards: {fleet_award: {icon_attachment: :blob}})

          memberships.filter_map do |membership|
            next unless feature_enabled?("fleet_awards", membership.fleet)

            held = membership.fleet_membership_awards.reject(&:expired?)
            next if held.empty?

            [membership.fleet, held.sort_by { |entry| [entry.fleet_award.kind, entry.fleet_award.rank] }]
          end
        end

        # Whether somebody is around is for the people who might go and find
        # them: their friends and fleet mates, not whoever opens their card.
        private def presence_visible?
          reader = current_resource_owner
          return false if reader.blank? || reader.id == @user.id
          return true if reader.friend_of?(@user)

          ::FleetMembership.kept.accepted
            .where(user_id: @user.id, fleet_id: reader.fleet_memberships.kept.accepted.select(:fleet_id))
            .exists?
        end

        private def set_user
          @user = User.find_by!(normalized_username: params[:username].downcase)

          authorize! @user, with: ::Public::UserPolicy
        end
      end
    end
  end
end
