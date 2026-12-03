# frozen_string_literal: true

module Api
  module V1
    # A Task Force lineup's seats, edited with the template editor's actions.
    class FleetTaskForceSlotsController < MissionSlotsController
      include FleetTaskForceLineupScoped

      skip_before_action :set_slottable
      skip_before_action :set_slot

      before_action :load_task_force!
      before_action :set_slottable, only: %i[create]
      before_action :set_slot, only: %i[update destroy]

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
