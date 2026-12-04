# frozen_string_literal: true

module V1
  module Schemas
    module Hangar
      # A level of a game place Fleetyards could not resolve.
      class GameLocationNode
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            id: {type: [:string, :null]},
            displayName: {type: [:string, :null]}
          },
          additionalProperties: false
        })
      end
    end
  end
end
