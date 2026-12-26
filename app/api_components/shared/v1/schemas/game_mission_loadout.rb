# frozen_string_literal: true

module Shared
  module V1
    module Schemas
      # A ship award the catalogue keeps as a fitting of the ship it is built
      # on: the fitting, and the ship whose page shows it.
      class GameMissionLoadout
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            id: {type: :string, format: :uuid},
            name: {type: :string},
            modelName: {type: :string},
            modelSlug: {type: :string}
          },
          additionalProperties: false,
          required: %w[id name modelName modelSlug]
        })
      end
    end
  end
end
