# frozen_string_literal: true

module Admin
  module V1
    module Schemas
      module Enums
        class AdminApiTokenAccessLevelEnum
          include OpenapiRuby::Components::Base

          schema({
            type: :string,
            enum: ::AdminApiToken::ACCESS_LEVELS,
            "x-enumNames": ::AdminApiToken::ACCESS_LEVELS.map { |value| transform_enum_key(value) }
          })
        end
      end
    end
  end
end
