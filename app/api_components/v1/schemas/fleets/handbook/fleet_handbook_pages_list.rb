# frozen_string_literal: true

module V1
  module Schemas
    module Fleets
      module Handbook
        class FleetHandbookPagesList
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              items: {type: :array, items: ::V1::Schemas::Fleets::Handbook::FleetHandbookPageRef}
            },
            required: %w[items]
          })
        end
      end
    end
  end
end
