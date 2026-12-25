# frozen_string_literal: true

module Shared
  module V1
    module Schemas
      class ComponentRelay
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            fuses: ComponentRelayFuses
          },
          additionalProperties: false,
          required: %w[fuses]
        })
      end
    end
  end
end
