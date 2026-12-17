# frozen_string_literal: true

module V1
  module Schemas
    module Models
      module Paints
        class ModelPaintMedia
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              fleetchartImage: {type: :string},
              # Repaints the model's textured holo: its body's base-colour map,
              # its occlusion/roughness/metallic map, and the stencil sheet of a
              # paint with artwork of its own. The lite maps fit the lite holo.
              holoTexture: {type: [:string, :null]},
              holoTextureOrm: {type: [:string, :null]},
              holoTextureStencil: {type: [:string, :null]},
              holoTextureLite: {type: [:string, :null]},
              holoTextureOrmLite: {type: [:string, :null]},
              holoTextureStencilLite: {type: [:string, :null]},
              storeImage: ::Shared::V1::Schemas::MediaFile,
              # The ship's renders in this paint. A list carries the flight
              # pose's four; one ship's paints carry every view and pose.
              **::ModelPaint::VIEW_ATTACHMENT_NAMES.to_h { |name|
                [name.to_s.camelize(:lower).to_sym, ::Shared::V1::Schemas::MediaFile]
              }
            },
            additionalProperties: false
          })
        end
      end
    end
  end
end
