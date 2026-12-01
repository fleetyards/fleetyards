# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      class FleetTaskForceVehicleCreateInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            vehicleId: {type: :string, format: :uuid}
          },
          additionalProperties: false,
          required: %w[vehicleId]
        })
      end
    end
  end
end
