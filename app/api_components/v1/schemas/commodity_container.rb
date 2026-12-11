# frozen_string_literal: true

module V1
  module Schemas
    # A container one commodity is hauled in, as its page shows it.
    class CommodityContainer
      include OpenapiRuby::Components::Base

      schema({
        type: :object,
        properties: {
          key: {type: :string, description: "The look's name in the export, e.g. crate_idl_metal_8scu"},
          name: {type: :string},
          size: {type: :number, description: "In SCU"},
          media: ::Shared::V1::Schemas::ItemMedia
        },
        additionalProperties: false,
        required: %w[key name size media]
      })
    end
  end
end
