# frozen_string_literal: true

FactoryBot.define do
  factory :cargo_container do
    sequence(:sc_key) { |n| "crate_test_#{n}_8scu" }
    name { "Test Crate, 8 SCU" }
    size { 8 }

    trait :with_angled_view do
      angled_view { Rack::Test::UploadedFile.new(Rails.root.join("test/fixtures/files/test.png"), "image/png") }
    end

    trait :with_textured_holo do
      holo_textured { Rack::Test::UploadedFile.new(Rails.root.join("test/fixtures/holo/plain.glb"), "model/gltf-binary") }
    end
  end
end
