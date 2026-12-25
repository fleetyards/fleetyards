# frozen_string_literal: true

FactoryBot.define do
  factory :vehicle_loadout do
    # A ship in a hangar to take the owner and the model from, and, with
    # `active`, to fly the loadout.
    transient do
      vehicle { nil }
      active { false }
    end

    sequence(:name) { |n| "#{Faker::Lorem.word} #{n}" }
    url { "https://erkul.games/loadout/#{SecureRandom.hex(8)}" }
    user { vehicle&.user || association(:user) }
    model { vehicle&.model || association(:model, production_status: "flight-ready") }

    after(:create) do |loadout, context|
      context.vehicle&.update!(active_loadout: loadout) if context.active
    end

    trait :active do
      active { true }
    end

    trait :fleetyards do
      kind { "fleetyards" }
      url { nil }
    end

    # A fitting the game ships, which nobody owns.
    trait :system do
      fleetyards
      user { nil }
      public { true }
      sequence(:sc_key) { |n| "test_ship_collector_#{n}" }
      sc_version { ::ScData::Source.version }
    end
  end
end
