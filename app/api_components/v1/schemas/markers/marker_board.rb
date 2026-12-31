# frozen_string_literal: true

module V1
  module Schemas
    module Markers
      class MarkerBoard
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            markers: {type: :array, items: Marker, description: "The user's own"},
            squad: {type: :array, items: SquadMarker, description: "What the others in the user's squad share"}
          },
          additionalProperties: false,
          required: %w[markers squad]
        })
      end
    end
  end
end
