# frozen_string_literal: true

FactoryBot.define do
  factory :ore do
    sequence(:sc_key) { |n| "ore#{n}_ore" }
    sequence(:sc_ref) { |n| Digest::UUID.uuid_v5(Digest::UUID::DNS_NAMESPACE, "ore-#{n}") }
    sequence(:name) { |n| "Ore #{n} (Ore)" }
    version { ScData::Source.version }

    transient do
      resistance { 0.5 }
      instability { 550 }
      with_build { true }
    end

    after(:create) do |ore, evaluator|
      next unless evaluator.with_build

      ore.builds.create!(
        environment: ScData::Source.environment,
        version: ore.version,
        name: ore.read_attribute(:name),
        resistance: evaluator.resistance,
        instability: evaluator.instability
      )

      ore.association(:build).reset
      ore.association(:last_build).reset
    end
  end

  factory :deposit do
    sequence(:sc_key) { |n| "commonshipmineables_rock#{n}" }
    sequence(:sc_ref) { |n| Digest::UUID.uuid_v5(Digest::UUID::DNS_NAMESPACE, "deposit-#{n}") }
    sequence(:name) { |n| "Rock #{n}" }
    version { ScData::Source.version }
  end

  factory :deposit_build do
    deposit
    environment { ScData::Source.environment }
    version { ScData::Source.version }
    sequence(:name) { |n| "Rock #{n}" }
    category { "ship" }
    setting { "surface" }
  end

  factory :deposit_ore do
    deposit_build
    ore
    min_percentage { 44 }
    max_percentage { 100 }
    sequence(:position) { |n| n }
  end

  factory :deposit_spawn do
    deposit_build
    sequence(:provider_key) { |n| "hpp_place#{n}" }
    share { 0.25 }
  end
end
