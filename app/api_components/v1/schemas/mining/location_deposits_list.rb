# frozen_string_literal: true

module V1
  module Schemas
    module Mining
      class LocationDepositsList
        include OpenapiRuby::Components::Base

        schema({type: :array, items: ::V1::Schemas::Mining::LocationDeposit})
      end
    end
  end
end
