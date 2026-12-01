# frozen_string_literal: true

module Admin
  module V1
    module Schemas
      class AdminApiTokenList
        include OpenapiRuby::Components::Base

        schema({
          type: :array,
          items: ::Admin::V1::Schemas::AdminApiToken
        })
      end
    end
  end
end
