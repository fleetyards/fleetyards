# frozen_string_literal: true

module V1
  module Schemas
    class ComponentPortsIndex
      include OpenapiRuby::Components::Base

      schema({
        type: :array,
        items: ::V1::Schemas::ComponentPorts
      })
    end
  end
end
