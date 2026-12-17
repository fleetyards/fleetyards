# frozen_string_literal: true

module Admin
  module V1
    module Schemas
      module Models
        module Paints
          class AdminModelPaintMedia
            include OpenapiRuby::Components::Base

            schema({
              type: :object,
              properties: {
                fleetchartImage: {type: :string},
                rsiStoreImage: ::Shared::V1::Schemas::MediaFile,
                storeImage: ::Shared::V1::Schemas::MediaFile,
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
end
