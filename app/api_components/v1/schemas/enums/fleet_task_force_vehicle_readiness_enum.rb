# frozen_string_literal: true

module V1
  module Schemas
    module Enums
      class FleetTaskForceVehicleReadinessEnum
        include OpenapiRuby::Components::Base

        schema({
          type: :string,
          enum: ::FleetTaskForceVehicle::READINESS
        })
      end
    end
  end
end
