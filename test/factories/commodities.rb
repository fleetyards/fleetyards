# frozen_string_literal: true

FactoryBot.define do
  factory :commodity do
    sequence(:sc_key) { |n| "items_commodities_test_#{n}" }
    version { ScData::Source.version }

    # The facts live on the build, so they are handed to the build below rather
    # than set on the row.
    transient do
      with_build { true }

      CommodityBuild::FACTS.excluding(:name, :commodity_type, :description, :counted, :consumable, :container_sizes).each { |fact| add_attribute(fact) { nil } }
      sequence(:name) { |n| "#{Faker::Commerce.material} #{n}" }
      commodity_type { "metal" }
      description { Faker::Lorem.sentence }
      counted { false }
      consumable { false }
      container_sizes { [] }
    end

    # A build describing the commodity, mirroring what a load leaves behind.
    # Keyed on the row's own version, so `create(:commodity, version: <older>)`
    # is retired here too.
    after(:create) do |commodity, evaluator|
      next unless evaluator.with_build
      next if commodity.version.blank?

      facts = CommodityBuild::FACTS.index_with { |fact| evaluator.public_send(fact) }
      commodity.builds.create!(environment: ScData::Source.environment, version: commodity.version, **facts)

      # Saved again for the slug, which is made from the name the build now has.
      commodity.association(:build).reset
      commodity.association(:last_build).reset
      commodity.save!
    end

    # For tests that manage builds themselves and would otherwise collide with
    # the one above on the unique index.
    trait :without_build do
      with_build { false }
    end

    trait :with_store_image do
      store_image { Rack::Test::UploadedFile.new(Rails.root.join("test/fixtures/files/test.png"), "image/png") }
    end

    # What the export actually ships for a commodity, and what the loader
    # attaches: the game draws these icons from vectors.
    trait :with_vector_store_image do
      store_image { Rack::Test::UploadedFile.new(Rails.root.join("test/fixtures/files/vector.svg"), "image/svg+xml") }
    end

    trait :mineral do
      commodity_type { "mineral" }
    end

    trait :with_uex_mapping do
      sequence(:uex_id) { |n| n }
      sequence(:uex_code) { |n| "UEXC#{n}" }
    end
  end
end
