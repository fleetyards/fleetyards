# frozen_string_literal: true

module V1
  module Schemas
    module Mining
      class OreDetail < ::V1::Schemas::Mining::Ore
        schema({
          properties: {
            optimalWindowMidpoint: {type: [:number, :null]},
            optimalWindowRandomness: {type: [:number, :null]},
            optimalWindowThinness: {type: [:number, :null]},
            explosionMultiplier: {type: [:number, :null]},
            clusterFactor: {type: [:number, :null]},
            # In g/cm3, the same as tonnes per cubic metre.
            density: {type: [:number, :null]},
            deposits: {type: :array, items: ::V1::Schemas::Mining::OreDeposit}
          },
          required: %w[
            optimalWindowMidpoint optimalWindowRandomness optimalWindowThinness
            explosionMultiplier clusterFactor density deposits
          ]
        })
      end
    end
  end
end
