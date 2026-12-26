# frozen_string_literal: true

module Admin
  module V1
    module Schemas
      module Models
        # The admin payload adds a few internal images to the public set. A $ref
        # cannot be merged into, so the extra properties inherit the shared
        # component rather than being merged into the property that points at it.
        class AdminModelMedia < ::V1::Schemas::ModelMedia
          include OpenapiRuby::Components::Base

          schema({
            properties: {
              fleetchartImage: {type: :string},
              extendedHolo: ::Shared::V1::Schemas::MediaFile,
              holoHull: ::Shared::V1::Schemas::MediaFile,
              extendedHoloHull: ::Shared::V1::Schemas::MediaFile,
              landedHoloHull: ::Shared::V1::Schemas::MediaFile,
              holoTexturedHull: ::Shared::V1::Schemas::MediaFile,
              extendedHoloTexturedHull: ::Shared::V1::Schemas::MediaFile,
              landedHoloTexturedHull: ::Shared::V1::Schemas::MediaFile,
              rsiStoreImage: ::Shared::V1::Schemas::MediaFile
            }
          })
        end
      end
    end
  end
end
