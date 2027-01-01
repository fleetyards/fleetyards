# frozen_string_literal: true

module V1
  module Schemas
    module Enums
      class SalvageMaterialSourceEnum
        include OpenapiRuby::Components::Base

        schema({
          type: :string,
          enum: ::SalvageReach::MATERIAL_SOURCES,
          "x-enumNames": ::SalvageReach::MATERIAL_SOURCES.map { |v| transform_enum_key(v) }
        })
      end
    end
  end
end
