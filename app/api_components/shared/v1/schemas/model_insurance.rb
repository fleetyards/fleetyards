# frozen_string_literal: true

module Shared
  module V1
    module Schemas
      class ModelInsurance
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          description: "What an insurance claim on the ship takes",
          properties: {
            claimMinutes: {type: :number, description: "Minutes until a claimed ship is delivered"},
            expeditedClaimMinutes: {type: :number, description: "Minutes left to wait when the claim is expedited"},
            expediteFee: {type: :number, description: "What expediting costs, in aUEC"}
          },
          additionalProperties: false,
          required: %w[claimMinutes expeditedClaimMinutes expediteFee]
        })
      end
    end
  end
end
