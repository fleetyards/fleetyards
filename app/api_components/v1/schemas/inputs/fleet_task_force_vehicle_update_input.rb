# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      class FleetTaskForceVehicleUpdateInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            readiness: ::V1::Schemas::Enums::FleetTaskForceVehicleReadinessEnum
          },
          additionalProperties: false,
          required: %w[readiness]
        })
      end
    end
  end
end
