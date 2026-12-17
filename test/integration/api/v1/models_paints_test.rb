# frozen_string_literal: true

require "openapi_helper"

class Api::V1::ModelsPaintsTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/models/{slug}/paints" do
    parameter name: "slug", in: :path, schema: {type: :string}, description: "Model slug", required: true

    get("Model Paints") do
      operationId "modelPaints"
      tags "Models"
      produces "application/json"

      response(200, "successful") do
        schema ::V1::Schemas::Models::Paints::ModelPaintsList
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  test "GET /models/:slug/paints returns paints" do
    model = create(:model, :with_paints)

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      assert_equal model.paints.count, parsed_body.count
      assert_operator parsed_body.count, :>, 0
    end
  end

  test "GET /models/:slug/paints carries the maps that repaint the textured holo" do
    model = create(:model)
    paint = create(:model_paint, model:)
    paint.holo_texture.attach(io: StringIO.new("webp"), filename: "flight_textured_gladiuspirate.webp")
    paint.holo_texture_orm.attach(io: StringIO.new("webp"), filename: "flight_textured_gladiuspirate_orm.webp")
    paint.holo_texture_stencil.attach(io: StringIO.new("webp"), filename: "flight_textured_gladiuspirate_stencil.webp")
    paint.holo_texture_lite.attach(io: StringIO.new("webp"), filename: "flight_textured_lite_gladiuspirate.webp")
    paint.holo_texture_orm_lite.attach(io: StringIO.new("webp"), filename: "flight_textured_lite_gladiuspirate_orm.webp")
    paint.holo_texture_stencil_lite.attach(io: StringIO.new("webp"), filename: "flight_textured_lite_gladiuspirate_stencil.webp")
    create(:model_paint, model:)

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      media = parsed_body.to_h { |entry| [entry["id"], entry["media"]] }

      assert_match(/flight_textured_gladiuspirate\.webp/, media[paint.id]["holoTexture"])
      assert_match(/flight_textured_gladiuspirate_orm\.webp/, media[paint.id]["holoTextureOrm"])
      assert_match(/flight_textured_gladiuspirate_stencil\.webp/, media[paint.id]["holoTextureStencil"])
      assert_match(/flight_textured_lite_gladiuspirate\.webp/, media[paint.id]["holoTextureLite"])
      assert_match(/flight_textured_lite_gladiuspirate_orm\.webp/, media[paint.id]["holoTextureOrmLite"])
      assert_match(/flight_textured_lite_gladiuspirate_stencil\.webp/, media[paint.id]["holoTextureStencilLite"])
      assert_equal 1, media.values.count { |entry| entry["holoTexture"] }
    end
  end

  test "GET /models/:slug/paints carries every view of each paint" do
    model = create(:model)
    paint = create(:model_paint, model:)
    paint.angled_view_colored.attach(io: StringIO.new("webp"), filename: "flight_angled_colored.webp")
    paint.landed_rear_view_colored.attach(io: StringIO.new("webp"), filename: "landed_rear_colored.webp")

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      media = parsed_body.first["media"]

      assert_match(/flight_angled_colored\.webp/, media.dig("angledViewColored", "url"))
      assert_match(/landed_rear_colored\.webp/, media.dig("landedRearViewColored", "url"))
    end
  end

  test "GET /models/:slug/paints returns 404 for unknown model" do
    assert_api_response :get, 404, path_params: {slug: "unknown-model"}
  end
end
