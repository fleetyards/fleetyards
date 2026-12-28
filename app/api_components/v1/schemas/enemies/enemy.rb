# frozen_string_literal: true

module V1
  module Schemas
    module Enemies
      class Enemy
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            name: {type: :string, description: "The player's RSI handle"},
            note: {type: :string},
            addedAt: {type: :string, format: "date-time"}
          },
          required: %w[name note addedAt]
        })
      end
    end
  end
end
