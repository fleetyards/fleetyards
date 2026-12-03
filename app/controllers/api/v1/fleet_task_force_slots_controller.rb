# frozen_string_literal: true

module Api
  module V1
    # A Task Force lineup's seats, edited with the template editor's actions,
    # and the members who usually fly each one.
    class FleetTaskForceSlotsController < MissionSlotsController
      include FleetTaskForceLineupScoped

      skip_before_action :set_slottable
      skip_before_action :set_slot

      before_action :load_task_force!
      before_action :set_slottable, only: %i[create]
      before_action :set_slot, only: %i[update destroy candidates]

      # The whole list in order, the first being who usually flies the seat.
      # Members are named by username and must belong to the fleet; the ship
      # is the lineup's own, so an entry names no ship.
      def candidates
        authorize_task_force!

        usernames = Array(params[:candidates])
          .map { |entry| entry.permit(:username)[:username].to_s.downcase }
          .compact_blank
          .uniq
        members = fleet_members_by_username(usernames)

        MissionSlotCandidate.transaction do
          @slot.mission_slot_candidates.delete_all
          usernames.each_with_index do |username, position|
            member = members[username]
            raise ActiveRecord::RecordNotFound, "member not in fleet" if member.blank?

            @slot.mission_slot_candidates.create!(fleet_member: member, position:)
          end
        end

        @slot.mission_slot_candidates.reset
        render :show
      rescue ActiveRecord::RecordInvalid => e
        render json: ValidationError.new("fleet_task_force_slots.candidates", errors: e.record.errors), status: :bad_request
      end

      private def fleet_members_by_username(usernames)
        @fleet.fleet_memberships.kept.accepted
          .joins(:user)
          .where(users: {normalized_username: usernames})
          .includes(:user)
          .index_by { |member| member.user.normalized_username }
      end

      private def find_slottable(type, id)
        case type
        when "MissionTeam" then (@team.id == id) ? @team : nil
        when "MissionShip" then @team.mission_ships.find_by(id:)
        end
      end

      private def set_slot
        @slot = task_force_slots.find(params[:id])
      end

      private def authorize_slot!(_record, _slottable, to: nil)
        authorize_task_force!
      end

      private def subscription_fleet
        @fleet
      end
    end
  end
end
