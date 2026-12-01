# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      class FleetMembershipAwardInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            awardId: {type: :string, format: :uuid},
            note: {type: [:string, :null], maxLength: ::FleetMembershipAward::NOTE_LIMIT},
            expiresAt: {type: [:string, :null], format: "date-time", description: "Only for qualifications"}
          },
          required: %w[awardId],
          additionalProperties: false
        })
      end
    end
  end
end
