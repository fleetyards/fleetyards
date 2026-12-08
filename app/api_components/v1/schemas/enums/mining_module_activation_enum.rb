# frozen_string_literal: true

module V1
  module Schemas
    module Enums
      # A module that sits in its slot for good, or one fired off for a while.
      class MiningModuleActivationEnum
        include OpenapiRuby::Components::Base

        VALUES = %w[passive active].freeze

        schema({
          type: :string,
          enum: VALUES,
          "x-enumNames": VALUES.map { |value| transform_enum_key(value) }
        })
      end
    end
  end
end
