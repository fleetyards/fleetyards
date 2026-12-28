# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      class EnemyInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            note: {type: :string, maxLength: ::Enemy::MAX_NOTE_LENGTH, description: "Left out: a stored note stays as it is"},
            addedAt: {type: :string, format: "date-time", description: "Only used when the player is new on the list"}
          },
          additionalProperties: false
        })
      end
    end
  end
end
