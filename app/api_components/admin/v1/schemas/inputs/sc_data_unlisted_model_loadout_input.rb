# frozen_string_literal: true

module Admin
  module V1
    module Schemas
      module Inputs
        class ScDataUnlistedModelLoadoutInput
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              # The ship it is a fitting of.
              modelId: {type: :string, format: :uuid},
              # What the loadout is called on that ship.
              name: {type: :string}
            },
            additionalProperties: false,
            required: %w[modelId name]
          })
        end
      end
    end
  end
end
