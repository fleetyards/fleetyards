# frozen_string_literal: true

module V1
  module Schemas
    module Fleets
      module Handbook
        class FleetHandbookRankRestriction
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            description: "The lowest step on an award track that may read the page",
            properties: {
              id: {type: :string, format: :uuid},
              name: {type: :string},
              trackId: {type: :string, format: :uuid},
              trackName: {type: :string}
            },
            additionalProperties: false,
            required: %w[id name trackId trackName]
          })
        end
      end
    end
  end
end
