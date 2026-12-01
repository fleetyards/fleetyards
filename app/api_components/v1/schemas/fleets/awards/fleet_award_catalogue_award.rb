# frozen_string_literal: true

module V1
  module Schemas
    module Fleets
      module Awards
        class FleetAwardCatalogueAward
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              key: {type: :string},
              kind: ::V1::Schemas::Enums::FleetAwardKindEnum,
              name: {type: :string},
              description: {type: :string},
              symbol: ::V1::Schemas::Enums::FleetAwardSymbolEnum,
              adopted: {type: :boolean}
            },
            additionalProperties: false,
            required: %w[key kind name description symbol adopted]
          })
        end
      end
    end
  end
end
