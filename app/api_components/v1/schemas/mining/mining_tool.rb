# frozen_string_literal: true

module V1
  module Schemas
    module Mining
      # A hand-held mining tool.
      class MiningTool
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            slug: {type: :string},
            name: {type: :string},
            fracturePower: {type: :number},
            resistanceModifier: {type: [:number, :null]}
          },
          additionalProperties: false,
          required: %w[slug name fracturePower resistanceModifier]
        })
      end
    end
  end
end
