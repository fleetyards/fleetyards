# frozen_string_literal: true

module Admin
  module V1
    module Schemas
      # The secret is only ever returned here, once, when the token is created.
      class AdminApiTokenCreated
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            token: ::Admin::V1::Schemas::AdminApiToken,
            secret: {type: :string}
          },
          additionalProperties: false,
          required: %w[token secret]
        })
      end
    end
  end
end
