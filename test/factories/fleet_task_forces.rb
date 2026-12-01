# frozen_string_literal: true

FactoryBot.define do
  factory :fleet_task_force do
    fleet
    sequence(:name) { |n| "Task Force #{n}" }
    short_description { Faker::Lorem.sentence }
  end

  factory :fleet_task_force_vehicle do
    fleet_task_force
    vehicle
    status { "accepted" }
  end
end
