# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      class FleetHandbookPageInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            title: {type: :string},
            body: {type: [:string, :null]},
            minFleetRoleId: {type: [:string, :null], format: :uuid, description: "Lowest fleet role that may read the page"},
            minFleetAwardId: {type: [:string, :null], format: :uuid, description: "Lowest rank step on an award track that may read the page"}
          },
          additionalProperties: false
        })
      end
    end
  end
end
