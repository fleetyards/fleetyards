# frozen_string_literal: true

module Api
  module V1
    class CargoContainersController < ::Api::PublicBaseController
      skip_verify_authorized only: %i[index]

      def index
        @cargo_containers = CargoContainer.drawable.includes(:commodities)
      end
    end
  end
end
