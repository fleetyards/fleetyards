# frozen_string_literal: true

module V1
  module Schemas
    class CargoContainer
      include OpenapiRuby::Components::Base

      schema({
        type: :object,
        properties: {
          key: {type: :string, description: "The look's name in the export, e.g. crate_idl_metal_8scu"},
          name: {type: :string},
          size: {type: :number, description: "In SCU"},
          default: {type: :boolean, description: "Whether a container of this size looks like this when what is in it is unknown"},
          commodities: {type: :array, items: {type: :string}, description: "The slugs of the commodities hauled in it"},
          holoTextured: ::Shared::V1::Schemas::MediaFile
        },
        additionalProperties: false,
        required: %w[key name size default commodities holoTextured]
      })
    end
  end
end
