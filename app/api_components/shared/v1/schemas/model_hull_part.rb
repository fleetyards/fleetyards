# frozen_string_literal: true

module Shared
  module V1
    module Schemas
      class ModelHullPart
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            name: {type: :string},
            health: {type: :number},
            detachRatio: {type: :number, description: "The share of its health in damage at which the part detaches, as the game files state it. Absent for a part they give none."},
            category: ::Shared::V1::Schemas::Enums::ModelHullPartCategoryEnum
          },
          required: %w[name health category],
          additionalProperties: false

        })
      end
    end
  end
end
