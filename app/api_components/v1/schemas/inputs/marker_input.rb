# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      class MarkerInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            name: {type: :string, maxLength: ::Marker::MAX_NAME_LENGTH},
            note: {type: :string, maxLength: ::Marker::MAX_NOTE_LENGTH},
            kind: ::V1::Schemas::Enums::MarkerKindEnum,
            near: {type: [:string, :null], maxLength: ::Marker::MAX_NAME_LENGTH, description: "What the game called the place, nearest first: \"Levski · Nyx I\""},
            ship: {type: [:string, :null], description: "Class name of the user's ship the marker moves with"},
            received: {type: :boolean, description: "Came from somebody else"},
            position: ::V1::Schemas::Beacons::BeaconPosition
          },
          additionalProperties: false,
          required: %w[name kind position]
        })
      end
    end
  end
end
