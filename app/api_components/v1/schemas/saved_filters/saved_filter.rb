# frozen_string_literal: true

module V1
  module Schemas
    module SavedFilters
      class SavedFilter
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            id: {type: :string, format: :uuid},
            path: {type: :string},
            name: {type: :string},
            query: {type: :string, description: "The list's URL query, without the leading question mark"},
            createdAt: {type: :string, format: "date-time"},
            updatedAt: {type: :string, format: "date-time"}
          },
          required: %w[id path name query createdAt updatedAt]
        })
      end
    end
  end
end
