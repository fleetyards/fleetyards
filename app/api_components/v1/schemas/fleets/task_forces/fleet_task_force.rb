# frozen_string_literal: true

module V1
  module Schemas
    module Fleets
      module TaskForces
        class FleetTaskForce
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              id: {type: :string, format: :uuid},
              name: {type: :string},
              slug: {type: :string},
              shortDescription: {type: [:string, :null]},
              description: {type: [:string, :null]},
              homeLocation: {anyOf: [::Shared::V1::Schemas::LocationLink, {type: :null}]},
              homeSystem: {anyOf: [::Shared::V1::Schemas::LocationLink, {type: :null}]},
              # The planet or moon the home orbits the star as: Lorville is on
              # Hurston, Levski on Delamar. Null for a home at a star or a system.
              homeBody: {anyOf: [::Shared::V1::Schemas::LocationLink, {type: :null}]},
              vehicles: {
                type: :array,
                items: ::V1::Schemas::Fleets::TaskForces::FleetTaskForceVehicle
              },
              # The lineup and the ops it went out on, on a single Task Force
              # only: the list leaves them out.
              teamId: {type: :string, format: :uuid},
              slots: {
                type: :array,
                items: ::V1::Schemas::Fleets::Missions::MissionSlot
              },
              ships: {
                type: :array,
                items: ::V1::Schemas::Fleets::Missions::MissionShip
              },
              deployments: {
                type: :array,
                items: ::V1::Schemas::Fleets::TaskForces::FleetTaskForceDeployment
              },
              createdAt: {type: :string, format: "date-time"},
              updatedAt: {type: :string, format: "date-time"}
            },
            additionalProperties: false,
            required: %w[id name slug vehicles createdAt updatedAt]
          })
        end
      end
    end
  end
end
