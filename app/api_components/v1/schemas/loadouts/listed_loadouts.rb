# frozen_string_literal: true

module V1
  module Schemas
    module Loadouts
      class ListedLoadouts < ::Shared::V1::Schemas::BaseList
        include OpenapiRuby::Components::Base

        schema({
          properties: {
            items: {type: :array, items: {"$ref": "#/components/schemas/ListedLoadout"}}
          },
          required: %w[items]
        })
      end
    end
  end
end
