# frozen_string_literal: true

module V1
  module Schemas
    module Enums
      class ModelLoadoutStateEnum
        include OpenapiRuby::Components::Base

        schema({
          type: :string,
          enum: ::Model::LOADOUT_STATES,
          "x-enumNames": ::Model::LOADOUT_STATES.map { |v| transform_enum_key(v) }
        })
      end
    end
  end
end
