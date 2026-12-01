# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      class FleetTaskForceInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            name: {type: :string, maxLength: 255},
            shortDescription: {type: [:string, :null], maxLength: 255},
            description: {type: [:string, :null], maxLength: 5000},
            homeLocationId: {type: [:string, :null], format: :uuid}
          },
          additionalProperties: false
        })
      end
    end
  end
end
