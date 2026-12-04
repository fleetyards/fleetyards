# frozen_string_literal: true

FactoryBot.define do
  factory :vehicle_log_entry do
    title { Faker::Lorem.sentence(word_count: 3) }
    body { Faker::Lorem.paragraph }
    logged_at { Time.current }
    vehicle

    trait :public do
      public { true }
    end

    trait :game_sync do
      source { "game_sync" }
      external_id { SecureRandom.uuid }
      channel { "live" }
    end
  end
end
