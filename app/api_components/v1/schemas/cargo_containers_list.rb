# frozen_string_literal: true

module V1
  module Schemas
    class CargoContainersList
      include OpenapiRuby::Components::Base

      schema({
        type: :array,
        items: ::V1::Schemas::CargoContainer
      })
    end
  end
end
