# frozen_string_literal: true

module V1
  module Schemas
    module Fleets
      module TaskForces
        # An op a Task Force was built into.
        class FleetTaskForceDeployment
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              id: {type: :string, format: :uuid},
              slug: {type: :string},
              title: {type: :string},
              status: ::V1::Schemas::Enums::FleetEventStatusEnum,
              startsAt: {type: [:string, :null], format: "date-time"}
            },
            additionalProperties: false,
            required: %w[id slug title status startsAt]
          })
        end
      end
    end
  end
end
