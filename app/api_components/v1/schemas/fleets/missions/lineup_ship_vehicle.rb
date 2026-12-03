# frozen_string_literal: true

module V1
  module Schemas
    module Fleets
      module Missions
        # A member's own ship that a flight's or Task Force's spot is, and the
        # event spots built from them. The name and owner stay null where the
        # owner keeps them to themselves.
        class LineupShipVehicle
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              id: {type: :string, format: :uuid},
              name: {type: [:string, :null]},
              username: {type: [:string, :null]}
            },
            required: %w[id name username],
            additionalProperties: false
          })
        end
      end
    end
  end
end
