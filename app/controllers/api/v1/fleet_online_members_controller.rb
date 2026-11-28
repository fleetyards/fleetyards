# frozen_string_literal: true

module Api
  module V1
    # Who in the fleet is around right now, for the dashboard. Read off the
    # presence set like every other online dot, and as private as they are: a
    # member who hides their status is left out rather than shown as offline,
    # except to themselves.
    class FleetOnlineMembersController < ::Api::BaseController
      LIMIT = 24

      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "fleet", "fleet:read" },
        unless: :user_signed_in?,
        only: %i[index]

      before_action :set_fleet

      def index
        authorize! with: FleetMembershipPolicy, context: {fleet: @fleet}

        # One read of the presence set and one of the roster's ids, met in
        # Ruby, so the query that loads members is only as large as who is
        # online in this fleet. The panel asks once and then follows presence
        # pushes, so this runs on a visit rather than on a timer.
        members = @fleet.fleet_memberships.kept.accepted
        online_ids = members.pluck(:user_id).to_set & online_user_ids
        reader_id = current_resource_owner.id

        online = members
          .joins(:user)
          .where(user_id: online_ids.to_a)
          .merge(User.where(show_online_status: true).or(User.where(id: reader_id)))
          .includes(user: User::AVATAR_PRELOADS)
          .to_a

        # The reader first, then their friends: the people they would go and find.
        @friend_ids = current_resource_owner.friends.where(id: online.map(&:user_id)).pluck(:id).to_set
        @total_count = online.size
        @members = online
          .sort_by { |membership| [rank(membership, reader_id), shown_name(membership).downcase] }
          .first(LIMIT)
      end

      private def rank(membership, reader_id)
        return 0 if membership.user_id == reader_id

        @friend_ids.include?(membership.user_id) ? 1 : 2
      end

      # Sorted by the name the panel shows, or the order reads as random.
      private def shown_name(membership)
        membership.nickname.presence || membership.user.username
      end

      private def set_fleet
        @fleet = authorized_scope(Fleet.all).find_by!(slug: params[:fleet_slug])
        authorize! @fleet, to: :show?
      end
    end
  end
end
