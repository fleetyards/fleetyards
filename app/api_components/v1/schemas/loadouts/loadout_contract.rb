# frozen_string_literal: true

module V1
  module Schemas
    module Loadouts
      class LoadoutContract
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            slug: {type: :string},
            name: {type: :string}
          },
          additionalProperties: false,
          required: %w[slug name]
        })
      end
    end
  end
end
