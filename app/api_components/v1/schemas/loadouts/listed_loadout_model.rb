# frozen_string_literal: true

module V1
  module Schemas
    module Loadouts
      class ListedLoadoutModel
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            id: {type: :string, format: :uuid},
            name: {type: :string},
            slug: {type: :string},
            manufacturerName: {type: [:string, :null]},
            storeImage: ::Shared::V1::Schemas::MediaFile
          },
          additionalProperties: false,
          required: %w[id name slug manufacturerName]
        })
      end
    end
  end
end
