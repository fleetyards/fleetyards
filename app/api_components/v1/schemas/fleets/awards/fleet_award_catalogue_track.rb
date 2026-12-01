# frozen_string_literal: true

module V1
  module Schemas
    module Fleets
      module Awards
        class FleetAwardCatalogueTrack
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              key: {type: :string},
              name: {type: :string},
              symbol: ::V1::Schemas::Enums::FleetAwardSymbolEnum,
              adopted: {type: :boolean},
              steps: {type: :array, items: {type: :string}, description: "Rank names, lowest first"}
            },
            additionalProperties: false,
            required: %w[key name symbol adopted steps]
          })
        end
      end
    end
  end
end
