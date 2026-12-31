# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      # Everybody who shall see the marker from now on.
      class MarkerSharingInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            squad: {type: :boolean, description: "The squad the user is in"},
            friends: {type: :boolean, description: "The user's friends"},
            fleetIds: {type: :array, items: {type: :string, format: :uuid}, description: "Those the user is not in are left out"}
          },
          additionalProperties: false,
          required: %w[squad friends fleetIds]
        })
      end
    end
  end
end
