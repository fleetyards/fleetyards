# frozen_string_literal: true

module Admin
  module V1
    module Schemas
      class AdminApiToken
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            id: {type: :string, format: :uuid},
            name: {type: :string},
            tokenPrefix: {type: :string},
            resourceAccess: {type: :array, items: ::Admin::V1::Schemas::Enums::AdminApiTokenResourceAccessEnum},
            accessLevel: ::Admin::V1::Schemas::Enums::AdminApiTokenAccessLevelEnum,
            expiresAt: {type: [:string, :null], format: "date-time"},
            revokedAt: {type: [:string, :null], format: "date-time"},
            lastUsedAt: {type: [:string, :null], format: "date-time"},
            lastUsedIp: {type: [:string, :null]},
            expired: {type: :boolean},
            revoked: {type: :boolean},
            createdAt: {type: :string, format: "date-time"},
            updatedAt: {type: :string, format: "date-time"}
          },
          additionalProperties: false,
          required: %w[
            id name tokenPrefix resourceAccess accessLevel expiresAt revokedAt lastUsedAt lastUsedIp
            expired revoked createdAt updatedAt
          ]
        })
      end
    end
  end
end
