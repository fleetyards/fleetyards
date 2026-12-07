# frozen_string_literal: true

module V1
  module Schemas
    module Mining
      class OresList
        include OpenapiRuby::Components::Base

        schema({type: :array, items: ::V1::Schemas::Mining::Ore})
      end
    end
  end
end
