# frozen_string_literal: true

module V1
  module Schemas
    module Loadouts
      class ListedLoadoutOwner
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            username: {type: :string},
            publicHangar: {type: :boolean, description: "Whether the owner's hangar can be opened"}
          },
          additionalProperties: false,
          required: %w[username publicHangar]
        })
      end
    end
  end
end
