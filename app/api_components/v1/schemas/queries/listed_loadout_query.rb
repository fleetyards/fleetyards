# frozen_string_literal: true

module V1
  module Schemas
    module Queries
      class ListedLoadoutQuery
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            nameCont: {type: :string},
            modelSlugEq: {type: :string},
            s: ::V1::Schemas::Enums::ListedLoadoutSortingEnum,
            sorts: {type: :array, items: ::V1::Schemas::Enums::ListedLoadoutSortingEnum}
          },
          additionalProperties: false,
          example: {}
        })
      end
    end
  end
end
