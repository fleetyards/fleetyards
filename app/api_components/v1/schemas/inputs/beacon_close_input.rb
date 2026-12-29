# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      class BeaconCloseInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            outcome: ::V1::Schemas::Enums::BeaconOutcomeEnum
          },
          additionalProperties: false,
          required: %w[outcome]
        })
      end
    end
  end
end
