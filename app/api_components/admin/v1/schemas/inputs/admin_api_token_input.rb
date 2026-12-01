# frozen_string_literal: true

module Admin
  module V1
    module Schemas
      module Inputs
        class AdminApiTokenInput
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              name: {type: :string, maxLength: ::AdminApiToken::NAME_MAX_LENGTH},
              resourceAccess: {type: :array, items: ::Admin::V1::Schemas::Enums::AdminApiTokenResourceAccessEnum, minItems: 1},
              accessLevel: ::Admin::V1::Schemas::Enums::AdminApiTokenAccessLevelEnum,
              expiresInDays: ::Admin::V1::Schemas::Enums::NullableAdminApiTokenLifetimeEnum
            },
            additionalProperties: false,
            required: %w[name resourceAccess accessLevel expiresInDays]
          })
        end
      end
    end
  end
end
