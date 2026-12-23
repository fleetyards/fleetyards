# frozen_string_literal: true

module V1
  module Schemas
    module Squads
      class SquadEventsList
        include OpenapiRuby::Components::Base

        schema({
          type: :array,
          items: ::V1::Schemas::Squads::SquadEvent
        })
      end
    end
  end
end
