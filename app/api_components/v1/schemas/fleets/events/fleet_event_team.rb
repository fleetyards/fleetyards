# frozen_string_literal: true

module V1
  module Schemas
    module Fleets
      module Events
        class FleetEventTeam
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              id: {type: :string, format: :uuid},
              fleetEventId: {type: :string, format: :uuid},
              title: {type: :string},
              description: {type: :string},
              position: {type: :integer},
              # The squadron or team this one was built from, if any.
              fleetSquadron: {anyOf: [::V1::Schemas::Fleets::Squadrons::FleetSquadronRef, {type: :null}]},
              # The Task Force this team was built from, if any.
              sourceTaskForceId: {type: [:string, :null], format: :uuid},
              slots: {
                type: :array,
                items: ::V1::Schemas::Fleets::Events::FleetEventSlot
              },
              ships: {
                type: :array,
                items: ::V1::Schemas::Fleets::Events::FleetEventShip
              }
            },
            required: %w[id fleetEventId title position slots ships],
            additionalProperties: false
          })
        end
      end
    end
  end
end
