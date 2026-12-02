# frozen_string_literal: true

module V1
  module Schemas
    module Fleets
      module Awards
        class PublicFleetAwardsList
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              tracks: {
                type: :array,
                items: {
                  type: :object,
                  properties: {
                    id: {type: :string, format: :uuid},
                    name: {type: :string}
                  },
                  required: %w[id name]
                }
              },
              items: {type: :array, items: ::V1::Schemas::Fleets::Awards::PublicFleetAward}
            },
            required: %w[tracks items]
          })
        end
      end
    end
  end
end
