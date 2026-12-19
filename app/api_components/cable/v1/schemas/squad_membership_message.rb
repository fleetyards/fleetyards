# frozen_string_literal: true

module Cable
  module V1
    module Schemas
      # Somebody joined or left the squad.
      class SquadMembershipMessage
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            type: {type: :string, enum: %w[joined left]},
            user: ::V1::Schemas::UserRefWithAvatar
          },
          additionalProperties: false,
          required: %w[type user]
        })
      end
    end
  end
end
