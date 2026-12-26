# frozen_string_literal: true

module V1
  module Schemas
    module Models
      module Salvage
        # One salvage ship against one hull. `seconds` is a single pass at the
        # base rate, null when the hull is out of reach.
        class ModelSalvager
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              slug: {type: :string},
              name: {type: :string},
              maxRadius: {type: :number},
              action: ::V1::Schemas::Enums::SalvageActionEnum,
              seconds: {type: [:number, :null]},
              storeImage: ::Shared::V1::Schemas::MediaFile
            },
            additionalProperties: false,
            required: %w[slug name maxRadius action seconds]
          })
        end
      end
    end
  end
end
