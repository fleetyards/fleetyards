# frozen_string_literal: true

module Shared
  module V1
    module Schemas
      class ModelPenetrationMultipliers
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          description: "The ship's multipliers on the damage a penetrating shot does to its fuses and components",
          properties: {
            fuse: {type: :number},
            component: {type: :number}
          },
          additionalProperties: false,
          required: %w[fuse component]
        })
      end
    end
  end
end
