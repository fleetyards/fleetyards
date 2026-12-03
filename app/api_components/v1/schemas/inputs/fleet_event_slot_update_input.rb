# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      class FleetEventSlotUpdateInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            title: {type: :string},
            description: {type: [:string, :null]},
            signupApproval: ::V1::Schemas::Enums::NullableFleetEventSignupApprovalEnum,
            requiredAwardIds: {type: :array, items: {type: :string, format: :uuid}, description: "Awards a member needs to sign up; a rank asks for that step or higher"}
          },
          additionalProperties: false
        })
      end
    end
  end
end
