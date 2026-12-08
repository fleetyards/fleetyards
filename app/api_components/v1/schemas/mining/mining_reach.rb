# frozen_string_literal: true

module V1
  module Schemas
    module Mining
      # Everything the mining calculator works from.
      class MiningReach
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            lasers: {type: :array, items: ::V1::Schemas::Mining::MiningLaser},
            modules: {type: :array, items: ::V1::Schemas::Mining::MiningModule},
            tools: {type: :array, items: ::V1::Schemas::Mining::MiningTool},
            rocks: {type: :array, items: ::V1::Schemas::Mining::MiningRock}
          },
          additionalProperties: false,
          required: %w[lasers modules tools rocks]
        })
      end
    end
  end
end
