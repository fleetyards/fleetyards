# frozen_string_literal: true

module V1
  module Schemas
    module Mining
      # A rock that spawns at a place, and the ores it holds.
      class LocationDeposit
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            name: {type: :string},
            category: ::V1::Schemas::Enums::MiningCategoryEnum,
            setting: ::V1::Schemas::Enums::NullableDepositSettingEnum,
            # Its share of the rocks the place offers that tool, 0 to 1.
            share: {type: :number},
            # The smallest and largest rock of the type: SCU, and mass in tonnes.
            scuMin: {type: [:number, :null]},
            scuMax: {type: [:number, :null]},
            massMin: {type: [:number, :null]},
            massMax: {type: [:number, :null]},
            ores: {type: :array, items: ::V1::Schemas::Mining::LocationDepositOre}
          },
          additionalProperties: false,
          required: %w[name category setting share scuMin scuMax massMin massMax ores]
        })
      end
    end
  end
end
