# frozen_string_literal: true

module V1
  module Schemas
    module Mining
      # A place a rock spawns. Asteroid fields have no page of their own, so
      # `location` is null for them and `name` is all they carry.
      class OreSpawn
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            name: {type: :string},
            location: {anyOf: [::Shared::V1::Schemas::LocationLink, {type: :null}]},
            # The rock's share of the rocks the place offers that tool, 0 to 1.
            share: {type: :number}
          },
          additionalProperties: false,
          required: %w[name location share]
        })
      end
    end
  end
end
