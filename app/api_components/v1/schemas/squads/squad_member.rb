# frozen_string_literal: true

module V1
  module Schemas
    module Squads
      class SquadMember
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            user: ::V1::Schemas::UserRefWithAvatar,
            status: {
              anyOf: [::V1::Schemas::Squads::SquadMemberStatus, {type: :null}],
              description: "Null once the member has sent nothing for a while"
            },
            at: {type: [:string, :null], format: "date-time"}
          },
          additionalProperties: false,
          required: %w[user status at]
        })
      end
    end
  end
end
