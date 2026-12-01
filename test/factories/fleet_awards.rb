# frozen_string_literal: true

FactoryBot.define do
  factory :fleet_award_track do
    fleet
    sequence(:name) { |n| "Track #{n}" }
  end

  factory :fleet_award do
    fleet
    kind { "qualification" }
    sequence(:name) { |n| "Award #{n}" }

    trait :commendation do
      kind { "commendation" }
    end

    trait :rank do
      kind { "rank" }
      fleet_award_track { association :fleet_award_track, fleet: fleet }
    end
  end
end
