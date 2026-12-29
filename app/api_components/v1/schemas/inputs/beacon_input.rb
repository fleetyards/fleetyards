# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      class BeaconInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            kind: ::V1::Schemas::Enums::BeaconKindEnum,
            note: {type: :string, maxLength: ::Beacon::MAX_NOTE_LENGTH},
            reward: {type: [:integer, :null], minimum: 1, maximum: ::Beacon::MAX_REWARD},
            helpersWanted: {type: :integer, minimum: 1, maximum: ::Beacon::MAX_HELPERS, default: 1},
            squad: {type: :boolean, description: "Send it to the squad the user is in"},
            friends: {type: :boolean, description: "Send it to the user's friends"},
            fleetIds: {type: :array, items: {type: :string, format: :uuid}, maxItems: ::Beacon::MAX_FLEETS},
            place: {anyOf: [::V1::Schemas::Beacons::BeaconPlace, {type: :null}]},
            position: {anyOf: [::V1::Schemas::Beacons::BeaconPosition, {type: :null}]},
            shard: {type: [:string, :null]}
          },
          additionalProperties: false,
          required: %w[kind]
        })
      end
    end
  end
end
