# frozen_string_literal: true

module Admin
  module V1
    module Schemas
      module Enums
        # Only ever used in a nullable position, so there is no non-null
        # sibling. See NullableInventoryItemTypeEnum for why nullable enums are
        # their own component instead of anyOf: [$ref, {type: :null}].
        class NullableEquipmentBackpackCompatibilityEnum
          include OpenapiRuby::Components::Base

          VALUES = (::EquipmentBuild.backpack_compatibilities.keys + [nil]).freeze

          schema({
            type: [:string, :null],
            enum: VALUES,
            "x-enumNames": ::EquipmentBuild.backpack_compatibilities.keys.map { |value| transform_enum_key(value) } + ["NULL"]
          })
        end
      end
    end
  end
end
