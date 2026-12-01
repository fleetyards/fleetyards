# frozen_string_literal: true

module V1
  module Schemas
    module Fleets
      module Awards
        class FleetAwardTracksList
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              items: {type: :array, items: ::V1::Schemas::Fleets::Awards::FleetAwardTrack}
            },
            required: %w[items]
          })
        end
      end
    end
  end
end
