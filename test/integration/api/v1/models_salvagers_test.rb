# frozen_string_literal: true

require "openapi_helper"

class Api::V1::ModelsSalvagersTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  ARM = {
    "salvage" => {
      "fracture" => {"min_radius" => 1.0, "max_radius" => 23.4, "time_per_metre" => 2.08},
      "disintegration" => {"max_radius" => 18.0, "time_per_metre" => 3.64}
    }
  }.freeze

  api_path "/models/{slug}/salvagers" do
    parameter name: "slug", in: :path, schema: {type: :string}, description: "Model slug", required: true

    get("Model Salvagers") do
      operationId "modelSalvagers"
      tags "Models"
      produces "application/json"

      response(200, "successful") do
        schema ::V1::Schemas::Models::Salvage::ModelSalvagers
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    @salvation = create(:model, name: "Salvation")
    create(:hardpoint, parent: @salvation, source: :game_files, component: create(:component, type_data: ARM))
  end

  test "GET /models/:slug/salvagers says how each salvager works the hull" do
    small = create(:model, sc_length: 12, sc_beam: 9, sc_height: 4)
    large = create(:model, sc_length: 40, sc_beam: 20, sc_height: 10)

    assert_api_response :get, 200, path_params: {slug: small.slug} do
      assert_in_delta 7.76, parsed_body["hullRadius"], 0.01
      assert_equal "disintegrate", parsed_body["salvagers"].sole["action"]
      assert_equal "Salvation", parsed_body["salvagers"].sole["name"]
    end

    assert_api_response :get, 200, path_params: {slug: large.slug} do
      assert_equal "fracture", parsed_body["salvagers"].sole["action"]
    end
  end

  test "GET /models/:slug/salvagers leaves out the salvager itself" do
    assert_api_response :get, 200, path_params: {slug: @salvation.slug} do
      assert_empty parsed_body["salvagers"]
    end
  end

  test "GET /models/:slug/salvagers compares nothing for an unmeasured hull" do
    model = create(:model, length: 0, sc_length: nil)

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      assert_nil parsed_body["hullRadius"]
      assert_empty parsed_body["salvagers"]
    end
  end

  test "GET /models/:slug/salvagers returns 404 for unknown model" do
    assert_api_response :get, 404, path_params: {slug: "unknown-model"}
  end
end
