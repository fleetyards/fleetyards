# frozen_string_literal: true

module V1
  module Schemas
    module Hangar
      class HangarStarmap
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            ships: {type: :array, items: HangarStarmapShip},
            lastSeen: {anyOf: [HangarStarmapLastSeen, {type: :null}]}
          },
          additionalProperties: false,
          required: %w[ships lastSeen]
        })
      end
    end
  end
end
