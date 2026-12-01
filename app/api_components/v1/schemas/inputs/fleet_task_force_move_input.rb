# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      class FleetTaskForceMoveInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            position: {type: :integer, minimum: 0, description: "Zero-based place in the fleet's order of Task Forces"}
          },
          required: %w[position],
          additionalProperties: false
        })
      end
    end
  end
end
