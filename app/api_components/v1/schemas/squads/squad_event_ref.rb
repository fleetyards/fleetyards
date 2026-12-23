# frozen_string_literal: true

module V1
  module Schemas
    module Squads
      class SquadEventRef
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            id: {type: :string, format: :uuid},
            occurrenceDate: {type: :string, format: :date},
            title: {type: :string},
            endsAt: {type: :string, format: "date-time"}
          },
          additionalProperties: false,
          required: %w[id title endsAt]
        })
      end
    end
  end
end
