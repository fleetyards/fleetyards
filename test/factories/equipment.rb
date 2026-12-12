# frozen_string_literal: true

DEFAULT_EQUIPMENT_FACTS = {
  equipment_type: "weapon",
  item_type: "assault_rifle",
  weapon_class: "ballistic",
  sub_type: "Medium",
  size: "2",
  hidden: false
}.freeze

FactoryBot.define do
  factory :equipment do
    sequence(:sc_key) { |n| "test_rifle_ballistic_#{n}" }
    version { ScData::Source.version }

    # The facts live on the build, so they are handed to the build below rather
    # than set on the row.
    transient do
      with_build { true }

      EquipmentBuild::FACTS.excluding(:name, *DEFAULT_EQUIPMENT_FACTS.keys).each { |fact| add_attribute(fact) { nil } }
      DEFAULT_EQUIPMENT_FACTS.each { |fact, value| add_attribute(fact) { value } }
      sequence(:name) { |n| "#{Faker::Company.name} Rifle #{n}" }
      manufacturer { nil }
    end

    # A build describing the item, mirroring what a load leaves behind. Keyed on
    # the row's own version, so `create(:equipment, version: <older>)` is retired
    # here too.
    after(:create) do |equipment, evaluator|
      next unless evaluator.with_build
      next if equipment.version.blank?

      facts = EquipmentBuild::FACTS.index_with { |fact| evaluator.public_send(fact) }
      facts[:manufacturer_id] = evaluator.manufacturer.id if evaluator.manufacturer

      equipment.builds.create!(environment: ScData::Source.environment, version: equipment.version, **facts)

      # Saved again for the slug, which is made from the name the build now has.
      equipment.association(:build).reset
      equipment.association(:last_build).reset
      equipment.save!
    end

    # For tests that manage builds themselves and would otherwise collide with
    # the one above.
    trait :without_build do
      with_build { false }
    end

    trait :with_store_image do
      store_image { Rack::Test::UploadedFile.new(Rails.root.join("test/fixtures/files/test.png"), "image/png") }
    end

    trait :attachment do
      equipment_type { "weapon_attachment" }
      item_type { "weapon_scope" }
      weapon_class { nil }
      sub_type { "IronSight" }
    end

    trait :magazine do
      equipment_type { "weapon_attachment" }
      item_type { "magazine" }
      weapon_class { nil }
      sub_type { "Magazine" }
      storage { 40 }
    end

    trait :armor do
      equipment_type { "armor" }
      item_type { "heavy_utility" }
      weapon_class { nil }
      sub_type { "Heavy" }
      slot { :torso }
      damage_reduction { 25 }
      temperature_rating { "-225 / 75 °C" }
      radiation_protection { 33_600 }
      radiation_scrub_rate { 147.42 }
      backpack_compatibility { :all }
    end

    trait :hidden do
      hidden { true }
    end
  end
end
