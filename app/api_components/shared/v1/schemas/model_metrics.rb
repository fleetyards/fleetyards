# frozen_string_literal: true

module Shared
  module V1
    module Schemas
      class ModelMetrics
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            beam: {type: :number},
            beamLabel: {type: :string},
            cargo: {type: :number},
            cargoLabel: {type: :string},
            # The hull's cargo plus the largest cargo module each slot takes.
            maxCargo: {type: :number},
            maxCargoLabel: {type: :string},
            personalInventory: {type: :number},
            personalInventoryLabel: {type: [:string, :null]},
            # Berths, so a bunk counts twice. Absent rather than 0 for an interior
            # from before its ship's rework, which places no beds at all.
            beds: {type: :integer},
            # As delivered, so the beds of the stock modules are in it already.
            # Absent for a ship without any.
            medicalBeds: ::Shared::V1::Schemas::MedicalBeds,
            # The most beds of each tier the ship's modules can bring. A slot
            # takes one module, so the tiers are alternatives, not a sum.
            moduleMedicalBeds: {type: :array, items: ::Shared::V1::Schemas::MedicalBedTier},
            # Absent for a ship without any.
            ejectionSeats: {type: :integer},
            # Each holds one full suit. Absent for a ship without any.
            suitLockers: {type: :integer},
            # Absent for a ship without one.
            fabricator: ::Shared::V1::Schemas::ModelFabricator,
            fleetchartOffsetLength: {type: :number},
            fleetchartOffsetBeam: {type: :number},
            extendedLength: {type: :number},
            extendedLengthLabel: {type: :string},
            extendedBeam: {type: :number},
            extendedBeamLabel: {type: :string},
            extendedHeight: {type: :number},
            extendedHeightLabel: {type: :string},
            # Not nullable, and not required either: `Jbuilder.ignore_nil` drops
            # the key entirely when a model has no landed measurement, so the
            # payload never carries a null for these. Declaring them nullable
            # would describe a value the API does not send.
            landedLength: {type: :number},
            landedLengthLabel: {type: :string},
            landedBeam: {type: :number},
            landedBeamLabel: {type: :string},
            landedHeight: {type: :number},
            landedHeightLabel: {type: :string},
            extendedFleetchartOffsetLength: {type: :number},
            extendedFleetchartOffsetBeam: {type: :number},
            landedFleetchartOffsetLength: {type: :number},
            landedFleetchartOffsetBeam: {type: :number},
            height: {type: :number},
            heightLabel: {type: :string},
            hydrogenFuelTankSize: {type: :number},
            isGroundVehicle: {type: :boolean},
            length: {type: :number},
            lengthLabel: {type: :string},
            mass: {type: :number},
            massLabel: {type: :string},
            hullHealth: {type: :number},
            hullParts: {
              type: :array,
              items: Shared::V1::Schemas::ModelHullPart
            },
            hullDoors: {
              type: :array,
              items: Shared::V1::Schemas::ModelHullDoor
            },
            insurance: Shared::V1::Schemas::ModelInsurance,
            penetrationMultipliers: Shared::V1::Schemas::ModelPenetrationMultipliers,
            quantumFuelTankSize: {type: :number},
            weaponPoolSize: {type: :number},
            weaponRegenModifier: Shared::V1::Schemas::ModelWeaponRegenModifier,
            signatureCrossSection: Shared::V1::Schemas::ModelSignatureCrossSection,
            size: {type: :string},
            sizeLabel: {type: :string},
            dockSize: {type: :string},
            vehicleSize: {type: [:string, :null]}
          },
          additionalProperties: false

        })
      end
    end
  end
end
