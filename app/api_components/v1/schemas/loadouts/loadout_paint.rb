# frozen_string_literal: true

module V1
  module Schemas
    module Loadouts
      class LoadoutPaint
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            id: {type: :string, format: :uuid},
            name: {type: :string},
            slug: {type: :string},
            storeImage: ::Shared::V1::Schemas::MediaFile
          },
          additionalProperties: false,
          required: %w[id name slug]
        })
      end
    end
  end
end
