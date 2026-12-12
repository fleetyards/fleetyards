# frozen_string_literal: true

module V1
  module Schemas
    module Models
      module Salvage
        # A salvage ship and the limits of its strongest structural arm. A
        # limit is null for an arm without that field.
        class ModelSalvageShip
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              slug: {type: :string},
              name: {type: :string},
              disintegrationMaxRadius: {type: [:number, :null]},
              fractureMaxRadius: {type: [:number, :null]},
              materials: {type: :array, items: ModelSalvageMaterial},
              storeImage: ::Shared::V1::Schemas::MediaFile
            },
            additionalProperties: false,
            required: %w[slug name disintegrationMaxRadius fractureMaxRadius materials]
          })
        end
      end
    end
  end
end
