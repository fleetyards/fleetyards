# frozen_string_literal: true

module V1
  module Schemas
    module Fleets
      module Logistics
        class FleetInventory
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              id: {type: :string, format: :uuid},
              name: {type: :string},
              slug: {type: :string},
              description: {type: :string},
              visibility: ::V1::Schemas::Enums::FleetInventoryVisibilityEnum,
              fleetSquadrons: {
                type: :array,
                items: ::V1::Schemas::Fleets::Squadrons::FleetSquadronRef
              },
              location: {type: :string},
              linkedLocation: {anyOf: [::Shared::V1::Schemas::LocationLink, {type: :null}]},
              entriesCount: {type: :integer},
              totalScu: {type: :number},
              totalUnits: {type: :number},
              inTransitScu: {type: :number},
              inTransitUnits: {type: :number},
              manager: FleetInventoryManager,
              imagePreset: {type: [:string, :null]},
              # The most it takes, and the room it is kept in, in metres. Neither on a
              # ship's inventory, which is its ship's hold.
              capacityScu: {type: [:integer, :null], description: "With dimensions, the whole SCU they have room for"},
              dimensions: {anyOf: [::Shared::V1::Schemas::CargoHoldDimension, {type: :null}]},
              image: ::Shared::V1::Schemas::MediaFile,
              createdAt: {type: :string, format: "date-time"},
              updatedAt: {type: :string, format: "date-time"}
            },
            additionalProperties: false,
            required: %w[id name slug visibility entriesCount totalScu totalUnits createdAt updatedAt]
          })
        end
      end
    end
  end
end
