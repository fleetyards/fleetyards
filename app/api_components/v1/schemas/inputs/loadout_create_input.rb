# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      class LoadoutCreateInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            modelId: {type: :string, format: :uuid, description: "The ship model the loadout is for"}
          }.merge(::V1::Schemas::Inputs::VehicleLoadoutInput.schema["properties"]),
          required: %w[modelId],
          additionalProperties: false
        })
      end
    end
  end
end
