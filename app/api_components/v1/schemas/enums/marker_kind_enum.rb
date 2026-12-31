# frozen_string_literal: true

module V1
  module Schemas
    module Enums
      class MarkerKindEnum
        include OpenapiRuby::Components::Base

        VALUES = ::Marker::KINDS

        schema({
          type: :string,
          enum: VALUES,
          "x-enumNames": VALUES.map { |value| transform_enum_key(value) }
        })
      end
    end
  end
end
