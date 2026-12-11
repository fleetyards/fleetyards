# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      class FleetInventoryCreateInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            name: {type: :string},
            description: {type: [:string, :null]},
            managedBy: {type: [:string, :null], format: :uuid},
            visibility: ::V1::Schemas::Enums::FleetInventoryVisibilityEnum,
            fleetSquadronIds: {type: :array, items: {type: :string, format: :uuid}},
            location: {type: [:string, :null]},
            # One of our places the text names, where it is one.
            locationId: {type: [:string, :null], format: :uuid},
            image: {type: [:string, :null]},
            imagePreset: {type: [:string, :null]},
            # The most it takes, or the room it is kept in, in metres.
            capacityScu: {type: [:integer, :null], minimum: 1, description: "Ignored when dimensions are given: the capacity is then what fits in them"},
            dimensions: {anyOf: [::Shared::V1::Schemas::CargoHoldDimension, {type: :null}]}
          },
          required: %w[name],
          additionalProperties: false
        })
      end
    end
  end
end
