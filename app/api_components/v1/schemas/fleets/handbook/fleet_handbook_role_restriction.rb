# frozen_string_literal: true

module V1
  module Schemas
    module Fleets
      module Handbook
        class FleetHandbookRoleRestriction
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            description: "The lowest fleet role that may read the page",
            properties: {
              id: {type: :string, format: :uuid},
              name: {type: :string}
            },
            additionalProperties: false,
            required: %w[id name]
          })
        end
      end
    end
  end
end
