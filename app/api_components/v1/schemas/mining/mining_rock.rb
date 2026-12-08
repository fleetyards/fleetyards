# frozen_string_literal: true

module V1
  module Schemas
    module Mining
      # A kind of rock, how large it gets and what cracking it costs.
      class MiningRock
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            name: {type: :string},
            category: ::V1::Schemas::Enums::MiningCategoryEnum,
            setting: ::V1::Schemas::Enums::NullableDepositSettingEnum,
            scuMin: {type: [:number, :null]},
            scuMax: {type: [:number, :null]},
            massMin: {type: [:number, :null]},
            massMax: {type: [:number, :null]},
            # Fracture power a tonne of rock soaks up.
            decayPerMass: {type: [:number, :null]},
            ores: {type: :array, items: ::V1::Schemas::Mining::MiningLink}
          },
          additionalProperties: false,
          required: %w[name category setting scuMin scuMax massMin massMax decayPerMass ores]
        })
      end
    end
  end
end
