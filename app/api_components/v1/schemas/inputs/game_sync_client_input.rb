# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      class GameSyncClientInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            name: {type: :string, maxLength: 100},
            version: {type: :string, maxLength: 50}
          },
          additionalProperties: false
        })
      end
    end
  end
end
