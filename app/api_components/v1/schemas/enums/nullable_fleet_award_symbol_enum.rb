# frozen_string_literal: true

module V1
  module Schemas
    module Enums
      class NullableFleetAwardSymbolEnum
        include OpenapiRuby::Components::Base

        VALUES = (::FleetAward::SYMBOLS + [nil]).freeze

        schema({
          type: [:string, :null],
          enum: VALUES,
          "x-enumNames": ::FleetAward::SYMBOLS.map { |value| transform_enum_key(value) } + ["NULL"]
        })
      end
    end
  end
end
