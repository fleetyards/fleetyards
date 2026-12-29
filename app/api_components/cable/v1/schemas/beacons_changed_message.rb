# frozen_string_literal: true

module Cable
  module V1
    module Schemas
      # A beacon the reader may see came, changed or went. Clients load the beacons
      # again.
      class BeaconsChangedMessage
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            type: {type: :string, enum: %w[changed]},
            id: {type: [:string, :null], format: :uuid, description: "Null when the user's squad or fleets changed"}
          },
          additionalProperties: false,
          required: %w[type id]
        })
      end
    end
  end
end
