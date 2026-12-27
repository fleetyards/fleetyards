# frozen_string_literal: true

module Shared
  module V1
    module Schemas
      class ComponentRelayFuses
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            slots: {type: :integer, description: "How many fuses the relay holds"},
            health: {type: :number, description: "The health of the fuse it comes with, absent when it comes empty"}
          },
          additionalProperties: false,
          required: %w[slots]
        })
      end
    end
  end
end
