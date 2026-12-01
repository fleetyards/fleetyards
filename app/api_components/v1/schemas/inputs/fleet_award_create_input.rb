# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      class FleetAwardCreateInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            kind: ::V1::Schemas::Enums::FleetAwardKindEnum,
            trackId: {type: [:string, :null], format: :uuid, description: "Required for a rank, refused otherwise"},
            name: {type: :string},
            description: {type: [:string, :null]},
            color: {type: [:string, :null]},
            symbol: ::V1::Schemas::Enums::NullableFleetAwardSymbolEnum,
            icon: {type: [:string, :null]}
          },
          required: %w[kind name],
          additionalProperties: false
        })
      end
    end
  end
end
