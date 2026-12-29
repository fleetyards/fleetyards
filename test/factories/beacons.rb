# frozen_string_literal: true

FactoryBot.define do
  factory :beacon do
    user
    kind { "medical" }

    transient { to { [] } }

    beacon_fleets { to.map { |fleet| BeaconFleet.new(fleet:) } }
  end
end
