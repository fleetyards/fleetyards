# frozen_string_literal: true

module Api
  module V1
    # A Task Force lineup's ships. They follow what is stationed, so a ship is
    # only renamed, described or moved here, never added or taken out.
    class FleetTaskForceShipsController < MissionShipsController
      include FleetTaskForceLineupScoped

      skip_before_action :set_fleet
      skip_before_action :set_mission
      skip_before_action :set_team
      skip_before_action :set_ship

      before_action :load_task_force!
      before_action :set_ship, only: %i[update]

      private def ship_params
        super.slice(:title, :description)
      end

      private def allowed_model_ids_param
        nil
      end

      private def authorize_ship!(_record, to: nil)
        authorize_task_force!
      end
    end
  end
end
