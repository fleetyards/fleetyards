# frozen_string_literal: true

module Shared
  module V1
    module Schemas
      class Component
        include OpenapiRuby::Components::Base

        # The shapes a component's type data takes, shared with the slimmer
        # records that carry it.
        TYPE_DATA = {
          anyOf: [
            ::Shared::V1::Schemas::ComponentQuantumDrive,
            ::Shared::V1::Schemas::ComponentJumpDrive,
            ::Shared::V1::Schemas::ComponentArmor,
            ::Shared::V1::Schemas::CargoHold,
            ::Shared::V1::Schemas::FuelTank,
            ::Shared::V1::Schemas::ComponentThruster,
            ::Shared::V1::Schemas::ComponentWeapon,
            ::Shared::V1::Schemas::ComponentMissile,
            ::Shared::V1::Schemas::ComponentBomb,
            ::Shared::V1::Schemas::ComponentMissileRack,
            ::Shared::V1::Schemas::ComponentTractorBeam,
            ::Shared::V1::Schemas::ComponentShield,
            ::Shared::V1::Schemas::ComponentCooler,
            ::Shared::V1::Schemas::ComponentRadar,
            ::Shared::V1::Schemas::ComponentController,
            ::Shared::V1::Schemas::ComponentShieldController,
            ::Shared::V1::Schemas::ComponentMissileController,
            ::Shared::V1::Schemas::ComponentTurret,
            ::Shared::V1::Schemas::ComponentPowerPlant,
            ::Shared::V1::Schemas::ComponentMiningModule,
            ::Shared::V1::Schemas::ComponentSalvageModifier,
            ::Shared::V1::Schemas::ComponentSalvageController,
            ::Shared::V1::Schemas::ComponentSalvageCarrier,
            ::Shared::V1::Schemas::ComponentEmp,
            ::Shared::V1::Schemas::ComponentQuantumEnforcement,
            ::Shared::V1::Schemas::ComponentLifeSupport,
            ::Shared::V1::Schemas::ComponentRelay
          ]
        }.freeze

        schema({
          type: :object,
          properties: {
            id: {type: :string, format: :uuid},
            name: {type: :string},
            slug: {type: :string},
            scKey: {type: :string},
            scRef: {type: :string},

            hidden: {type: :boolean},
            retired: {type: :boolean},
            # Whether the catalogue lists this entry. A ship's hardpoint list
            # reads it to decide whether the part is a link, so the two cannot
            # disagree about what we show.
            catalogued: {type: :boolean},

            category: {type: :string},
            type: ::Shared::V1::Schemas::Enums::ComponentTypeEnum,
            subType: {type: :string},

            description: {type: :string},

            # A port and the item that fits it name a shared tag: `tags` is
            # what this item carries, `requiredTags` what it demands of the
            # port. Both are needed to answer "does this fit".
            tags: {type: :array, items: {type: :string}},
            requiredTags: {type: :array, items: {type: :string}},

            # Left as the string main documents. It is an object really, but
            # nothing has ever emitted it, and correcting the type registers as
            # a breaking change on every path `Component` nests under -- which
            # oasdiff reports under a *different* path on each run, so no
            # ignore list can match it reliably (measured: 4 of 6 identical
            # runs failed). It comes back with the parser cleanup that gives
            # these hashes consistent keys, as one deliberate change rather
            # than a flaky check.
            inventoryConsumption: {type: :string},

            # What it takes up on a cargo grid.
            gridCells: ::Shared::V1::Schemas::ComponentGridCells,
            # The model of the frame it stands in there. Detail responses only.
            gridFrame: ::Shared::V1::Schemas::MediaFile,

            grade: {type: :string},
            gradeLabel: {type: :string},
            size: {type: :string},
            itemClass: ::Shared::V1::Schemas::Enums::ComponentItemClassEnum,
            itemClassLabel: {type: :string},

            availability: Shared::V1::Schemas::ItemAvailability,

            manufacturer: {"$ref": "#/components/schemas/Manufacturer"},

            media: Shared::V1::Schemas::ItemMedia,

            typeData: TYPE_DATA,

            durability: ::Shared::V1::Schemas::ComponentDurability,

            # Absent for an item whose temperature model is switched off, which
            # is most of them.
            temperature: ::Shared::V1::Schemas::ComponentTemperature,
            misfire: ::Shared::V1::Schemas::ComponentMisfire,

            # Detail responses only -- a list omits it rather than paying an
            # association hit per row, which is why it is not required.
            hardpoints: {type: :array, items: ::Shared::V1::Schemas::Hardpoint},

            createdAt: {type: :string, format: "date-time"},
            updatedAt: {type: :string, format: "date-time"}
          },
          additionalProperties: false,
          required: %w[id name slug hidden retired catalogued availability media createdAt updatedAt]
        })
      end
    end
  end
end
