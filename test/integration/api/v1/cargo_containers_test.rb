# frozen_string_literal: true

require "openapi_helper"

class Api::V1::CargoContainersTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/cargo-containers" do
    get("Cargo containers") do
      operationId "cargoContainers"
      tags "Commodities"
      produces "application/json"

      response(200, "successful") { schema ::V1::Schemas::CargoContainersList }
    end
  end

  test "GET /cargo-containers lists the containers that can be drawn, smallest first" do
    gold = create(:commodity)
    default = create(:cargo_container, :with_textured_holo, default: true)
    small = create(:cargo_container, :with_textured_holo, size: 0.125, commodities: [gold])
    create(:cargo_container, default: true)
    create(:cargo_container, :with_textured_holo)

    assert_api_response :get, 200 do
      assert_equal [small.sc_key, default.sc_key], parsed_body.pluck("key")
      assert_equal [0.125, 8.0], parsed_body.pluck("size")
      assert_equal [[gold.slug], []], parsed_body.pluck("commodities")
      assert_equal "plain.glb", parsed_body.first.dig("holoTextured", "name")
    end
  end
end
