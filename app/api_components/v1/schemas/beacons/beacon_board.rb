# frozen_string_literal: true

module V1
  module Schemas
    module Beacons
      class BeaconBoard
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            own: {anyOf: [Beacon, {type: :null}], description: "The user's open beacon"},
            beacons: {type: :array, items: Beacon, description: "Open beacons of the user's squad and fleets, newest first"},
            fleets: {type: :array, items: ::V1::Schemas::FleetRef, description: "The fleets the user can send a beacon to"}
          },
          additionalProperties: false,
          required: %w[own beacons fleets]
        })
      end
    end
  end
end
