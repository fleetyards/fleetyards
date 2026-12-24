# frozen_string_literal: true

module Shared
  module V1
    module Schemas
      class Equipment
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            id: {type: :string, format: :uuid},
            name: {type: :string},
            slug: {type: :string},
            scRef: {type: [:string, :null], description: "The game's own GUID for the item"},
            description: {type: [:string, :null]},

            equipmentType: ::Shared::V1::Schemas::Enums::EquipmentTypeEnum,
            itemType: {type: [:string, :null]},
            subType: {type: [:string, :null]},
            weaponClass: {type: [:string, :null]},

            # In the caller's locale, from the same vocabulary the filter
            # endpoints answer with.
            equipmentTypeLabel: {type: [:string, :null]},
            itemTypeLabel: {type: [:string, :null]},
            subTypeLabel: {type: [:string, :null]},
            weaponClassLabel: {type: [:string, :null]},
            slotLabel: {type: [:string, :null]},

            slot: {type: [:string, :null]},
            size: {type: [:string, :null]},
            grade: {type: [:string, :null]},
            rateOfFire: {type: [:number, :null]},
            range: {type: [:number, :null]},
            storage: {type: [:number, :null]},
            alphaDamage: {type: [:number, :null], description: "The most one shot deals across the weapon's fire modes"},
            dps: {type: [:number, :null], description: "The most damage per second across the weapon's fire modes"},
            stats: {
              description: "What the gear does, from the game files; on the detail payload only, and absent for gear the files give nothing for",
              anyOf: [::Shared::V1::Schemas::EquipmentStats, {type: :null}]
            },

            # What the piece costs a cargo grid or an inventory, and the box it
            # fills once it snaps to one and stops sharing space.
            volume: {type: [:number, :null]},
            volumeDimensions: {
              type: [:object, :null],
              properties: {
                x: {type: :number},
                y: {type: :number},
                z: {type: :number}
              },
              additionalProperties: false
            },

            damageReduction: {type: [:number, :null]},
            temperatureRating: {type: [:string, :null]},
            radiationProtection: {type: [:number, :null]},
            radiationScrubRate: {type: [:number, :null]},
            gForceTolerance: {type: [:number, :null]},
            coreCompatibility: {type: [:string, :null]},
            coreCompatibilityLabel: {type: [:string, :null]},
            backpackCompatibility: {type: [:string, :null]},
            backpackCompatibilityLabel: {type: [:string, :null]},

            manufacturer: {"$ref": "#/components/schemas/Manufacturer"},

            availability: Shared::V1::Schemas::ItemAvailability,

            storeImage: ::Shared::V1::Schemas::MediaFile,
            media: ::Shared::V1::Schemas::ItemMedia,
            fit: {
              description: "What decides where the item may be worn or carried; absent for everything else",
              anyOf: [::Shared::V1::Schemas::EquipmentFit, {type: :null}]
            },
            inventory: {
              description: "What a worn piece can hold; absent for anything without storage of its own",
              anyOf: [::Shared::V1::Schemas::EquipmentInventory, {type: :null}]
            },
            headWear: {
              description: "What the item does to a character's hair and head while worn; absent for anything not worn on the head",
              anyOf: [::Shared::V1::Schemas::EquipmentHeadWear, {type: :null}]
            },
            attachPoints: {
              type: [:object, :null],
              description: "Where the item is hung when stowed -- on a back mount, in a holster, on a core -- by helper name; on the detail payload only",
              additionalProperties: ::Shared::V1::Schemas::AttachPoint
            },

            retired: {type: :boolean},

            createdAt: {type: :string, format: "date-time"},
            updatedAt: {type: :string, format: "date-time"}
          },
          additionalProperties: false,
          required: %w[id name slug availability retired createdAt updatedAt]
        })
      end
    end
  end
end
