# frozen_string_literal: true

module V1
  module Schemas
    module Models
      module Salvage
        class ModelSalvageTarget
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              slug: {type: :string},
              name: {type: :string},
              hullRadius: {type: :number},
              action: ::V1::Schemas::Enums::SalvageActionEnum,
              seconds: {type: [:number, :null]}
            },
            additionalProperties: false,
            required: %w[slug name hullRadius action seconds]
          })
        end
      end
    end
  end
end
