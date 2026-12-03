# frozen_string_literal: true

module V1
  module Schemas
    module Fleets
      module Awards
        class FleetAwardCatalogue
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              awards: {type: :array, items: ::V1::Schemas::Fleets::Awards::FleetAwardCatalogueAward},
              tracks: {type: :array, items: ::V1::Schemas::Fleets::Awards::FleetAwardCatalogueTrack}
            },
            additionalProperties: false,
            required: %w[awards tracks]
          })
        end
      end
    end
  end
end
