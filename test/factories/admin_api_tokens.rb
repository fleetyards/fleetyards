FactoryBot.define do
  factory :admin_api_token do
    admin_user factory: %i[admin_user super_admin]
    sequence(:name) { |n| "Token #{n}" }
    resource_access { %w[feedback] }
    access_level { "read" }

    after(:build, &:generate)

    trait :read_write do
      access_level { "read_write" }
    end

    trait :expired do
      after(:create) { |token| token.update_columns(expires_at: 1.day.ago) }
    end

    trait :revoked do
      revoked_at { 1.hour.ago }
    end
  end
end
