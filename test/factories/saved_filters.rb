# frozen_string_literal: true

FactoryBot.define do
  factory :saved_filter do
    user
    path { "/hangar" }
    sequence(:name) { |n| "Filter #{n}" }
    query { "manufacturerIn=rsi" }
  end
end
