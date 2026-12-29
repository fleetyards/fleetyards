# frozen_string_literal: true

module V1
  module Schemas
    module Beacons
      class Beacon
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            id: {type: :string, format: :uuid},
            kind: ::V1::Schemas::Enums::BeaconKindEnum,
            note: {type: :string},
            reward: {type: [:integer, :null], description: "aUEC the caller promises; paid between the players in game"},
            user: ::V1::Schemas::UserRefWithAvatar,
            squad: {type: :boolean, description: "Sent to the caller's squad"},
            friends: {type: :boolean, description: "Sent to the caller's friends, and the user is the caller or one of them"},
            fleets: {type: :array, items: ::V1::Schemas::FleetRef, description: "The fleets it was sent to, as far as the user is in them"},
            place: {anyOf: [BeaconPlace, {type: :null}]},
            position: {anyOf: [BeaconPosition, {type: :null}], description: "Only for the caller and whoever is on the way"},
            shard: {type: [:string, :null], description: "The game server the caller plays on"},
            helpersWanted: {type: :integer, minimum: 1},
            helpers: {type: :array, items: ::V1::Schemas::UserRefWithAvatar, description: "Who is on the way, first come first. All of them for the caller and the helpers, otherwise those the user shares a squad or fleet with, or is friends with"},
            helperCount: {type: :integer, minimum: 0, description: "How many are on the way"},
            helping: {type: :boolean, description: "The user is on the way"},
            declined: {type: :boolean, description: "The caller sent the user away, who cannot answer again"},
            createdAt: {type: :string, format: "date-time"},
            expiresAt: {type: :string, format: "date-time"}
          },
          additionalProperties: false,
          required: %w[id kind note reward user squad friends fleets place position shard helpersWanted helpers helperCount helping declined createdAt expiresAt]
        })
      end
    end
  end
end
