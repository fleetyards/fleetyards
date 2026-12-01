# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      class FleetAwardUpdateInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            name: {type: :string},
            description: {type: [:string, :null]},
            color: {type: [:string, :null]},
            symbol: ::V1::Schemas::Enums::NullableFleetAwardSymbolEnum,
            icon: {type: [:string, :null]}
          },
          additionalProperties: false
        })
      end
    end
  end
end
