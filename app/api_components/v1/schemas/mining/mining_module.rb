# frozen_string_literal: true

module V1
  module Schemas
    module Mining
      # A laser module that changes what cracking takes.
      class MiningModule
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            slug: {type: :string},
            name: {type: :string},
            activation: ::V1::Schemas::Enums::MiningModuleActivationEnum,
            # Percent changes, as the game prints them.
            fracturePower: {type: [:number, :null]},
            resistanceModifier: {type: [:number, :null]}
          },
          additionalProperties: false,
          required: %w[slug name activation fracturePower resistanceModifier]
        })
      end
    end
  end
end
