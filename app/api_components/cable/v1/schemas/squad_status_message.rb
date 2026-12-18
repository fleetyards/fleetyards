# frozen_string_literal: true

module Cable
  module V1
    module Schemas
      # A member's latest vitals. Clients treat a member as stale after about
      # ten seconds without one; the server forgets the status after fifteen.
      class SquadStatusMessage
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            type: {type: :string, enum: %w[status]},
            user: ::V1::Schemas::UserRefWithAvatar,
            status: ::V1::Schemas::Squads::SquadMemberStatus,
            at: {type: :string, format: "date-time"}
          },
          additionalProperties: false,
          required: %w[type user status at]
        })
      end
    end
  end
end
