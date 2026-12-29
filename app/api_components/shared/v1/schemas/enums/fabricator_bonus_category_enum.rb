# frozen_string_literal: true

module Shared
  module V1
    module Schemas
      module Enums
        # What a ship's fabricator crafts faster than others.
        class FabricatorBonusCategoryEnum
          include OpenapiRuby::Components::Base

          VALUES = ::ScData::Parser::Fabricators::BONUS_CATEGORIES.values

          schema({
            type: :string,
            enum: VALUES,
            "x-enumNames": VALUES.map { |value| transform_enum_key(value) }
          })
        end
      end
    end
  end
end
