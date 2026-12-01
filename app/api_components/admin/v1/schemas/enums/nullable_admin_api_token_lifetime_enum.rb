# frozen_string_literal: true

module Admin
  module V1
    module Schemas
      module Enums
        # Days until the token expires; null creates a token that never does.
        # Only ever used in a nullable position, so there is no non-null sibling.
        class NullableAdminApiTokenLifetimeEnum
          include OpenapiRuby::Components::Base

          schema({
            type: [:integer, :null],
            enum: ::AdminApiToken::LIFETIME_DAYS + [nil],
            "x-enumNames": ::AdminApiToken::LIFETIME_DAYS.map { |days| "DAYS_#{days}" } + ["NULL"]
          })
        end
      end
    end
  end
end
