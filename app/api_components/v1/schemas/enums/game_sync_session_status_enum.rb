# frozen_string_literal: true

module V1
  module Schemas
    module Enums
      class GameSyncSessionStatusEnum
        include OpenapiRuby::Components::Base

        VALUES = ::GameSync::Importer::OUTCOMES.map { |outcome| outcome.camelize(:lower) }.freeze

        schema({
          type: :string,
          enum: VALUES,
          "x-enumNames": VALUES.map { |value| transform_enum_key(value) }
        })
      end
    end
  end
end
