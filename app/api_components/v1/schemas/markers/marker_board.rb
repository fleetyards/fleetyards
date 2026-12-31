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
            shared: {type: :array, items: SharedMarker, maxItems: ::Marker::MAX_SEEN, description: "What others share with the user, latest first: their squad, friends and fleet mates"},
            fleets: {type: :array, items: ::V1::Schemas::FleetRef, description: "The fleets the user can share a marker with"},
            friendCount: {type: :integer, description: "How many friends would see one"}
          },
          additionalProperties: false,
          required: %w[markers shared fleets friendCount]
        })
      end
    end
  end
end
