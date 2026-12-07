# frozen_string_literal: true

module V1
  module Schemas
    module SavedFilters
      class SavedFiltersList
        include OpenapiRuby::Components::Base

        schema({type: :array, items: SavedFilter})
      end
    end
  end
end
