# frozen_string_literal: true

module V1
  module Schemas
    module Enums
      # The tool a rock is mined with: a ship, a ground vehicle or by hand.
      class MiningCategoryEnum
        include OpenapiRuby::Components::Base

        schema({
          type: :string,
          enum: ::DepositBuild::CATEGORIES,
          "x-enumNames": ::DepositBuild::CATEGORIES.map { |value| transform_enum_key(value) }
        })
      end
    end
  end
end
