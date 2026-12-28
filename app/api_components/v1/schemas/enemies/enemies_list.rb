# frozen_string_literal: true

module V1
  module Schemas
    module Enemies
      class EnemiesList
        include OpenapiRuby::Components::Base

        schema({type: :array, items: Enemy})
      end
    end
  end
end
