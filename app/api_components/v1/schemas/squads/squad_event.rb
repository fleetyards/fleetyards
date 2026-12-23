# frozen_string_literal: true

module V1
  module Schemas
    module Squads
      class SquadEvent
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            id: {type: :string, format: :uuid},
            occurrenceDate: {type: :string, format: :date, description: "Set on a recurring event"},
            title: {type: :string},
            fleet: ::V1::Schemas::FleetRef,
            opensAt: {type: :string, format: "date-time", description: "From when the event's squad can be joined"},
            startsAt: {type: :string, format: "date-time"},
            endsAt: {type: :string, format: "date-time", description: "A default length after the start for an event without an end"},
            left: {type: :boolean, description: "The user left this event's squad, so nothing should join it for them"}
          },
          additionalProperties: false,
          required: %w[id title fleet opensAt startsAt endsAt left]
        })
      end
    end
  end
end
