# frozen_string_literal: true

module V1
  module Schemas
    module Enums
      class SalvageActionEnum
        include OpenapiRuby::Components::Base

        schema({
          type: :string,
          enum: ::SalvageReach::ACTIONS,
          "x-enumNames": ::SalvageReach::ACTIONS.map { |v| transform_enum_key(v) }
        })
      end
    end
  end
end
