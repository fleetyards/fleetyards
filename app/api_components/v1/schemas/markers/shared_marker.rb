# frozen_string_literal: true

module V1
  module Schemas
    module Markers
      # A marker somebody else shares with the reader.
      class SharedMarker
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            id: {type: :string, format: :uuid},
            name: {type: :string},
            note: {type: :string},
            kind: ::V1::Schemas::Enums::MarkerKindEnum,
            near: {type: [:string, :null], description: "What the game called the place, nearest first"},
            ship: {type: [:string, :null], description: "Class name of the user's ship the marker moves with"},
            received: {type: :boolean, description: "Came from somebody else"},
            position: ::V1::Schemas::Beacons::BeaconPosition,
            squad: {type: :boolean, description: "Shared with the squad the reader is in"},
            friends: {type: :boolean, description: "Shared with the owner's friends, and the reader is the owner or one of them"},
            fleets: {type: :array, items: ::V1::Schemas::FleetRef, description: "The fleets it is shared with, as far as the reader is in them"},
            location: {
              anyOf: [::Shared::V1::Schemas::LocationLink, {type: :null}],
              description: "The place it was saved near, else the planet or moon it stands on, else the system"
            },
            path: {
              type: :array, items: {type: :string, format: :uuid},
              description: "That location and every place it lies in, nearest first"
            },
            user: ::V1::Schemas::UserRefWithAvatar
          },
          additionalProperties: false,
          required: %w[id name note kind near ship received position squad friends fleets location path user]
        })
      end
    end
  end
end
