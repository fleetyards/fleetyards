# frozen_string_literal: true

FactoryBot.define do
  factory :fleet_handbook_page do
    fleet
    association :author, factory: :user
    sequence(:title) { |n| "Page #{n}" }
    body { Faker::Lorem.paragraph }
  end
end
