# frozen_string_literal: true

module V1
  module Schemas
    module Enums
      class NullableGameChannelEnum
        include OpenapiRuby::Components::Base

        VALUES = (::VehicleLogEntry::CHANNELS + [nil]).freeze

        schema({
          type: [:string, :null],
          enum: VALUES,
          "x-enumNames": ::VehicleLogEntry::CHANNELS.map { |value| transform_enum_key(value) } + ["NULL"]
        })
      end
    end
  end
end
