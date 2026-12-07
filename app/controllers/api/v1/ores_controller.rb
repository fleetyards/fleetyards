# frozen_string_literal: true

module Api
  module V1
    class OresController < ::Api::PublicBaseController
      skip_verify_authorized only: %i[index show]

      # Every ore at once: the export spawns fewer than 40.
      def index
        scope = Ore.current_version.includes(:build, :last_build, commodity: [:build, :last_build])
        scope = scope.mined_with(params[:category]) if ::DepositBuild::CATEGORIES.include?(params[:category])

        @ores = scope.sort_by { |ore| ore.name.to_s.downcase }
        @categories = Ore.categories(@ores.map(&:id))
      end

      def show
        @ore = Ore.current_version
          .includes(:build, :last_build, commodity: [:build, :last_build])
          .find_by!(slug: params[:slug].to_s.downcase)
        @categories = Ore.categories([@ore.id])
        @deposit_ores = @ore.current_deposit_ores
      end
    end
  end
end
