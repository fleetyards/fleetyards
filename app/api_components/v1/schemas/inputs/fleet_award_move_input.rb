# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      class FleetAwardMoveInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            position: {type: :integer, minimum: 0, description: "Zero-based place within the list the record is ordered in"}
          },
          required: %w[position],
          additionalProperties: false
        })
      end
    end
  end
end
