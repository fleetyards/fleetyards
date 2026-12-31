# frozen_string_literal: true

FactoryBot.define do
  factory :marker do
    user
    name { "Loot cave" }
    kind { "cave" }
    position { {"system" => "nyx", "body" => "Nyx1", "at" => "2026-12-30T12:00:00.000Z", "gameTime" => nil, "pos" => [6469339219.0, -3794425469.0, 1000012.0]} }
  end
end
