# frozen_string_literal: true

module V1
  module Schemas
    module Mining
      # A rock that carries the ore, with how much of it the ore makes up.
      class OreDeposit
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            name: {type: :string},
            category: ::V1::Schemas::Enums::MiningCategoryEnum,
            setting: ::V1::Schemas::Enums::NullableDepositSettingEnum,
            minPercentage: {type: :number},
            maxPercentage: {type: :number},
            spawns: {type: :array, items: ::V1::Schemas::Mining::OreSpawn}
          },
          additionalProperties: false,
          required: %w[name category setting minPercentage maxPercentage spawns]
        })
      end
    end
  end
end
