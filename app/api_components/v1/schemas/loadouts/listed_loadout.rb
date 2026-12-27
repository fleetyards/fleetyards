# frozen_string_literal: true

module V1
  module Schemas
    module Loadouts
      # A loadout its owner put on the public loadouts page. `active` and
      # `public` are always false: they are about the owner's own ships.
      class ListedLoadout
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: ::V1::Schemas::Vehicles::VehicleLoadout.schema["properties"].except("contracts").merge(
            "burstDps" => {type: [:number, :null], description: "Null until it has been worked out"},
            "model" => ::V1::Schemas::Loadouts::ListedLoadoutModel,
            "owner" => ::V1::Schemas::Loadouts::ListedLoadoutOwner
          ),
          additionalProperties: false,
          required: ::V1::Schemas::Vehicles::VehicleLoadout.schema["required"] + %w[burstDps model owner]
        })
      end
    end
  end
end
