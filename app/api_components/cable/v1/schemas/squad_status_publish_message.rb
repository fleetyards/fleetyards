# frozen_string_literal: true

module Cable
  module V1
    module Schemas
      # The member's own vitals, about once a second and at once when the
      # condition changes. Payloads over 2 KB and more than four a second are
      # dropped without an answer.
      class SquadStatusPublishMessage
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            action: {type: :string, enum: %w[publish]},
            status: ::V1::Schemas::Squads::SquadMemberStatus
          },
          additionalProperties: false,
          required: %w[action status]
        })
      end
    end
  end
end
