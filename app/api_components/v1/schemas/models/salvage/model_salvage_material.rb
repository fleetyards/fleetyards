# frozen_string_literal: true

module V1
  module Schemas
    module Models
      module Salvage
        # A commodity a salvager produces. `sold*` names the form a terminal
        # pays for -- the commodity itself, or what it refines into where it
        # sells nowhere raw -- and `price` is the best offer for it per SCU,
        # null where no terminal buys it.
        class ModelSalvageMaterial
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              source: ::V1::Schemas::Enums::SalvageMaterialSourceEnum,
              slug: {type: :string},
              name: {type: :string},
              soldSlug: {type: :string},
              soldName: {type: :string},
              price: {type: [:number, :null]}
            },
            additionalProperties: false,
            required: %w[source slug name soldSlug soldName price]
          })
        end
      end
    end
  end
end
