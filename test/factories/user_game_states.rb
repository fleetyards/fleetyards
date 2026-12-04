# frozen_string_literal: true

FactoryBot.define do
  factory :user_game_state do
    user
    uec_balance { 1_234_567 }
    uec_balance_at { 1.hour.ago }
  end
end
