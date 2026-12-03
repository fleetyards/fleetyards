# frozen_string_literal: true

module V1
  module Schemas
    module Fleets
      module TaskForces
        # A ship stationed with a Task Force, or one an officer asked its owner
        # for and is still waiting on.
        class FleetTaskForceVehicle
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              id: {type: :string, format: :uuid},
              status: ::V1::Schemas::Enums::FleetTaskForceVehicleStatusEnum,
              readiness: ::V1::Schemas::Enums::FleetTaskForceVehicleReadinessEnum,
              vehicle: ::V1::Schemas::Fleets::Squadrons::FleetSquadronVehicle,
              owner: ::V1::Schemas::UserRefWithAvatar,
              requestedByUsername: {type: [:string, :null]},
              acceptedAt: {type: [:string, :null], format: "date-time"},
              # The start of the last op that fielded the ship.
              lastFieldedAt: {type: [:string, :null], format: "date-time"},
              createdAt: {type: :string, format: "date-time"},
              updatedAt: {type: :string, format: "date-time"}
            },
            additionalProperties: false,
            required: %w[id status readiness vehicle owner createdAt updatedAt]
          })
        end
      end
    end
  end
end
