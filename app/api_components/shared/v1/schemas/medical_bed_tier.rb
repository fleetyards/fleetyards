# frozen_string_literal: true

module Shared
  module V1
    module Schemas
      class MedicalBedTier
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            # 1 the best: the game's Hospital, then Clinic, then Ambulance.
            tier: {type: [:integer, :null]},
            name: {type: :string},
            beds: {type: :integer}
          },
          additionalProperties: false,
          required: %w[tier name beds]
        })
      end
    end
  end
end
