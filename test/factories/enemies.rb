# frozen_string_literal: true

FactoryBot.define do
  factory :enemy do
    user
    sequence(:name) { |n| "Pirate_#{n}" }
    added_at { Time.current }
  end
end
