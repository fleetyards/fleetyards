# frozen_string_literal: true

module V1
  module Schemas
    module Hangar
      class OwnedComponentsList
        include OpenapiRuby::Components::Base

        schema({
          type: :array,
          items: ::V1::Schemas::Hangar::OwnedComponent
        })
      end
    end
  end
end
