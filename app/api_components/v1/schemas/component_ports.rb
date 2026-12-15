# frozen_string_literal: true

module V1
  module Schemas
    # A part's own ports, in its frame: its origin is where it attaches.
    class ComponentPorts
      include OpenapiRuby::Components::Base

      schema({
        type: :object,
        properties: {
          scKey: {type: :string, description: "The part's game-file key, lowercased"},
          ports: {type: :array, items: ::V1::Schemas::Models::LoadoutPreview::ModelLoadoutPreviewPort}
        },
        additionalProperties: false,
        required: %w[scKey ports]
      })
    end
  end
end
