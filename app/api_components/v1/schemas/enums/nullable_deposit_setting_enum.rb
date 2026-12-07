# frozen_string_literal: true

module V1
  module Schemas
    module Enums
      # Whether a ship rock lies in an asteroid field or on a surface. Null for
      # hand and vehicle rocks, which the game does not file either way.
      class NullableDepositSettingEnum
        include OpenapiRuby::Components::Base

        VALUES = (::DepositBuild::SETTINGS + [nil]).freeze

        schema({
          type: [:string, :null],
          enum: VALUES,
          "x-enumNames": ::DepositBuild::SETTINGS.map { |value| transform_enum_key(value) } + ["NULL"]
        })
      end
    end
  end
end
