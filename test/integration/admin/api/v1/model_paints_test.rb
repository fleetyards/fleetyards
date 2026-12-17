# frozen_string_literal: true

require "openapi_helper"

class Admin::Api::V1::ModelPaintsTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"admin/v1/schema"

  # Operation order matches the alphabetical load order of the original
  # spec files (create, destroy, index, show, update).

  api_path "/model-paints" do
    post("Create Model Paint") do
      operationId "createModelPaint"
      tags "ModelPaints"
      consumes "application/json"
      produces "application/json"

      request_body required: true, schema: ::Admin::V1::Schemas::Inputs::ModelPaintInput

      response(200, "successful") do
        schema ::Admin::V1::Schemas::Models::Paints::ModelPaint
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end

    get("Paints list") do
      operationId "listModelPaints"
      tags "ModelPaints"
      produces "application/json"

      parameter "$ref": "#/components/parameters/PageParameter"
      parameter name: "perPage", in: :query, schema: {type: :string, default: ModelPaint.default_per_page}, required: false
      parameter "$ref": "#/components/parameters/SortingParameter"
      parameter name: "q", in: :query,
        schema: ::Admin::V1::Schemas::Queries::ModelPaintQuery,
        style: :deepObject,
        explode: true,
        required: false

      response(200, "successful") do
        schema ::Admin::V1::Schemas::Models::Paints::ModelPaints
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  api_path "/model-paints/{id}" do
    parameter name: "id", in: :path, description: "Model Paint id", schema: {type: :string, format: :uuid}

    delete("Destroy Model Paint") do
      operationId "destroyModelPaint"
      tags "ModelPaints"
      produces "application/json"

      response(200, "successful") do
        schema ::Admin::V1::Schemas::Models::Paints::ModelPaint
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end

    get("Model Paint Detail") do
      operationId "modelPaint"
      tags "ModelPaints"
      produces "application/json"

      response(200, "successful") do
        schema ::Admin::V1::Schemas::Models::Paints::ModelPaint
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end

    put("Update Model Paint") do
      operationId "updateModelPaint"
      tags "ModelPaints"
      consumes "application/json"
      produces "application/json"

      request_body required: true, schema: ::Admin::V1::Schemas::Inputs::ModelPaintInput

      response(200, "successful") do
        schema ::Admin::V1::Schemas::Models::Paints::ModelPaint
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    @user = create(:admin_user, resource_access: [:model_paints])
  end

  # POST /model-paints
  test "POST /model-paints creates a paint" do
    model = create(:model)
    sign_in @user

    assert_api_response :post, 200, body: {name: "Midnight Blue", modelId: model.id} do
      assert_equal "Midnight Blue", parsed_body["name"]
    end
  end

  test "POST /model-paints returns 401 when not signed in" do
    model = create(:model)

    assert_api_response :post, 401, body: {name: "x", modelId: model.id}
  end

  test "POST /model-paints returns 403 for admin without access" do
    model = create(:model)
    sign_in create(:admin_user, resource_access: [])

    assert_api_response :post, 403, body: {name: "x", modelId: model.id}
  end

  # GET /model-paints
  test "GET /model-paints lists paints" do
    create_list(:model_paint, 3)
    sign_in @user

    assert_api_response :get, 200 do
      assert_equal 3, parsed_body["items"].count
    end
  end

  test "GET /model-paints filters by nameCont query" do
    paints = create_list(:model_paint, 3)
    sign_in @user

    assert_api_response :get, 200, params: {q: {"nameCont" => paints.first.name}} do
      assert_equal 1, parsed_body["items"].count
    end
  end

  test "GET /model-paints paginates with perPage" do
    create_list(:model_paint, 3)
    sign_in @user

    assert_api_response :get, 200, params: {perPage: 2} do
      assert_equal 2, parsed_body["items"].count
      assert_equal 2, parsed_body.dig("meta", "pagination", "totalPages")
    end
  end

  test "GET /model-paints returns 401 when not signed in" do
    assert_api_response :get, 401
  end

  test "GET /model-paints returns 403 for admin without access" do
    sign_in create(:admin_user, resource_access: [])

    assert_api_response :get, 403
  end

  # DELETE /model-paints/:id
  test "DELETE /model-paints/:id destroys the paint" do
    paint = create(:model_paint)
    sign_in @user

    assert_api_response :delete, 200, path_params: {id: paint.id}
  end

  test "DELETE /model-paints/:id returns 404 for missing id" do
    sign_in @user

    assert_api_response :delete, 404, path_params: {id: SecureRandom.uuid}
  end

  test "DELETE /model-paints/:id returns 401 when not signed in" do
    paint = create(:model_paint)

    assert_api_response :delete, 401, path_params: {id: paint.id}
  end

  test "DELETE /model-paints/:id returns 403 for admin without access" do
    paint = create(:model_paint)
    sign_in create(:admin_user, resource_access: [])

    assert_api_response :delete, 403, path_params: {id: paint.id}
  end

  # GET /model-paints/:id
  test "GET /model-paints/:id returns the paint" do
    paint = create(:model_paint)
    sign_in @user

    assert_api_response :get, 200, path_params: {id: paint.id}
  end

  test "GET /model-paints/:id returns 404 for missing id" do
    sign_in @user

    assert_api_response :get, 404, path_params: {id: SecureRandom.uuid}
  end

  test "GET /model-paints/:id returns 401 when not signed in" do
    paint = create(:model_paint)

    assert_api_response :get, 401, path_params: {id: paint.id}
  end

  test "GET /model-paints/:id returns 403 for admin without access" do
    paint = create(:model_paint)
    sign_in create(:admin_user, resource_access: [])

    assert_api_response :get, 403, path_params: {id: paint.id}
  end

  # PUT /model-paints/:id
  test "PUT /model-paints/:id updates the paint" do
    paint = create(:model_paint)
    sign_in @user

    assert_api_response :put, 200, path_params: {id: paint.id}, body: {name: "Updated Paint"} do
      assert_equal "Updated Paint", parsed_body["name"]
    end
  end

  # Clearing sends a null -- that is what the file input emits -- so the request
  # schema has to accept one, or the admin UI cannot remove a picture at all.
  test "PUT /model-paints/:id clears the store image" do
    paint = create(:model_paint)
    paint.store_image.attach(
      io: File.open(Rails.root.join("test/fixtures/files/test.png")),
      filename: "test.png",
      content_type: "image/png"
    )
    sign_in @user

    assert_api_response :put, 200, path_params: {id: paint.id}, body: {storeImage: nil}

    assert_not_predicate paint.reload.store_image, :attached?
  end

  test "PUT /model-paints/:id attaches an uploaded store image" do
    paint = create(:model_paint)
    blob = ActiveStorage::Blob.create_and_upload!(
      io: File.open(Rails.root.join("test/fixtures/files/test.png")),
      filename: "by-hand.png",
      content_type: "image/png"
    )
    sign_in @user

    assert_api_response :put, 200, path_params: {id: paint.id}, body: {name: paint.name, storeImage: blob.signed_id} do
      assert parsed_body.dig("media", "storeImage", "url").present?
    end

    assert_equal "by-hand.png", paint.reload.store_image.filename.to_s
  end

  test "PUT /model-paints/:id attaches an uploaded view of any pose" do
    paint = create(:model_paint)
    blob = ActiveStorage::Blob.create_and_upload!(
      io: File.open(Rails.root.join("test/fixtures/files/test.png")),
      filename: "landed-front.png",
      content_type: "image/png"
    )
    sign_in @user

    assert_api_response :put, 200, path_params: {id: paint.id}, body: {landedFrontViewColored: blob.signed_id} do
      assert parsed_body.dig("media", "landedFrontViewColored", "url").present?
    end

    assert_equal "landed-front.png", paint.reload.landed_front_view_colored.filename.to_s
  end

  test "PUT /model-paints/:id returns 404 for missing id" do
    sign_in @user

    assert_api_response :put, 404, path_params: {id: SecureRandom.uuid}, body: {name: "x"}
  end

  test "PUT /model-paints/:id returns 401 when not signed in" do
    paint = create(:model_paint)

    assert_api_response :put, 401, path_params: {id: paint.id}, body: {name: "x"}
  end

  test "PUT /model-paints/:id returns 403 for admin without access" do
    paint = create(:model_paint)
    sign_in create(:admin_user, resource_access: [])

    assert_api_response :put, 403, path_params: {id: paint.id}, body: {name: "x"}
  end
end
