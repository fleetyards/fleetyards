# frozen_string_literal: true

require "test_helper"
require "webmock/minitest"

class ModulesImporterTest < ActiveSupport::TestCase
  setup do
    create(:model, name: "Apollo Medivac")
  end

  def hangar_sync(image)
    create(
      :import,
      :hangar_sync,
      input: [{"type" => "component", "name" => "Apollo Tier 1 Module Right", "image" => image}]
    )
  end

  test "#run gives a new module the picture RSI serves for it" do
    url = "https://media.robertsspaceindustries.com/abc/source.jpg"
    stub_request(:get, url).to_return(status: 200, body: "image")
    hangar_sync(url)

    ModulesImporter.new.run

    assert_equal "source.jpg", ModelModule.sole.store_image.filename.to_s
  end

  test "#run never fetches a picture from outside RSI's image hosts" do
    internal = stub_request(:get, "http://127.0.0.1:8080/health.jpg").to_return(status: 200, body: "internal")
    hangar_sync("http://127.0.0.1:8080/health.jpg")

    ModulesImporter.new.run

    assert_not_requested internal
    refute ModelModule.sole.store_image.attached?
  end
end
