# frozen_string_literal: true

require "openapi_helper"

class Api::V1::ModelsSalvageTargetsTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  ARM = {
    "salvage" => {
      "fracture" => {"min_radius" => 1.0, "max_radius" => 23.4, "time_per_metre" => 2.08},
      "disintegration" => {"max_radius" => 18.0, "time_per_metre" => 3.64}
    }
  }.freeze

  api_path "/models/{slug}/salvage-targets" do
    parameter name: "slug", in: :path, schema: {type: :string}, description: "Model slug", required: true

    get("Model Salvage Targets") do
      operationId "modelSalvageTargets"
      tags "Models"
      produces "application/json"

      response(200, "successful") do
        schema ::V1::Schemas::Models::Salvage::ModelSalvageTargets
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  test "GET /models/:slug/salvage-targets lists every measured hull smallest first" do
    salvation = create(:model, name: "Salvation", sc_length: 30, sc_beam: 20, sc_height: 8)
    create(:hardpoint, parent: salvation, source: :game_files, component: create(:component, type_data: ARM))
    huge = create(:model, name: "Huge", sc_length: 200, sc_beam: 100, sc_height: 50)
    small = create(:model, name: "Small", sc_length: 12, sc_beam: 9, sc_height: 4)
    create(:model, length: 0, sc_length: nil)

    assert_api_response :get, 200, path_params: {slug: salvation.slug} do
      assert_in_delta 18.0, parsed_body["disintegrationMaxRadius"]
      assert_in_delta 23.4, parsed_body["fractureMaxRadius"]
      assert_equal [small.slug, huge.slug], parsed_body["targets"].pluck("slug")
      assert_equal %w[disintegrate out_of_reach], parsed_body["targets"].pluck("action")
    end
  end

  test "GET /models/:slug/salvage-targets is empty for a ship without a salvage arm" do
    model = create(:model)
    create(:model)

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      assert_nil parsed_body["disintegrationMaxRadius"]
      assert_nil parsed_body["fractureMaxRadius"]
      assert_empty parsed_body["targets"]
    end
  end

  test "GET /models/:slug/salvage-targets returns 404 for unknown model" do
    assert_api_response :get, 404, path_params: {slug: "unknown-model"}
  end
end
