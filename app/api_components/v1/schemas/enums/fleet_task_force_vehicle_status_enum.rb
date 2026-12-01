# frozen_string_literal: true

module V1
  module Schemas
    module Enums
      class FleetTaskForceVehicleStatusEnum
        include OpenapiRuby::Components::Base

        schema({
          type: :string,
          enum: ::FleetTaskForceVehicle::STATUSES
        })
      end
    end
  end
end
