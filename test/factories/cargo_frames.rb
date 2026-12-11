# frozen_string_literal: true

FactoryBot.define do
  factory :cargo_frame do
    sequence(:sc_key) { |n| "missile_frame_s#{n}_1_a" }

    trait :with_textured_holo do
      holo_textured { Rack::Test::UploadedFile.new(Rails.root.join("test/fixtures/holo/plain.glb"), "model/gltf-binary") }
    end
  end
end
