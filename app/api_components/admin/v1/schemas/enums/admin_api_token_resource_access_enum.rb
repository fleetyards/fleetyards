# frozen_string_literal: true

module Admin
  module V1
    module Schemas
      module Enums
        # The admin privileges a token can make use of.
        class AdminApiTokenResourceAccessEnum
          include OpenapiRuby::Components::Base

          schema({
            type: :string,
            enum: ::AdminApiToken::PRIVILEGES,
            "x-enumNames": ::AdminApiToken::PRIVILEGES.map { |value| transform_enum_key(value) }
          })
        end
      end
    end
  end
end
