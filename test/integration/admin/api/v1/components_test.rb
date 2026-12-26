# frozen_string_literal: true

require "openapi_helper"

class Admin::Api::V1::ComponentsTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"admin/v1/schema"

  # Operation order matches the alphabetical load order of the original
  # spec files (create, destroy, index, show, update).

  api_path "/components" do
    post("Create Component") do
      operationId "createComponent"
      tags "Components"
      consumes "application/json"
      produces "application/json"

      request_body required: true, schema: ::Admin::V1::Schemas::Inputs::ComponentInput

      response(200, "successful") do
        schema ::Admin::V1::Schemas::Component
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end

    get("Components list") do
      operationId "components"
      tags "Components"
      produces "application/json"

      parameter "$ref": "#/components/parameters/PageParameter"
      parameter name: "perPage", in: :query, schema: {type: :string, default: Component.default_per_page}, required: false
      parameter "$ref": "#/components/parameters/SortingParameter"
      parameter name: "q", in: :query,
        schema: ::Admin::V1::Schemas::Queries::ComponentQuery,
        style: :deepObject,
        explode: true,
        required: false
      parameter name: "cacheId", in: :query, schema: {type: :string}, required: false

      response(200, "successful") do
        schema ::Shared::V1::Schemas::Components
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  api_path "/components/{id}" do
    parameter name: "id", in: :path, description: "Component id", schema: {type: :string, format: :uuid}, required: true

    delete("Destroy Component") do
      operationId "destroyComponent"
      tags "Components"
      produces "application/json"

      response(200, "successful") do
        schema ::Admin::V1::Schemas::Component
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

    get("Component Detail") do
      operationId "component"
      tags "Components"
      produces "application/json"

      response(200, "successful") do
        schema ::Admin::V1::Schemas::Component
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

    put("Update Component") do
      operationId "updateComponent"
      tags "Components"
      consumes "application/json"
      produces "application/json"

      request_body required: true, schema: ::Admin::V1::Schemas::Inputs::ComponentInput

      response(200, "successful") do
        schema ::Admin::V1::Schemas::Component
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
    @user = create(:admin_user, resource_access: [:components])
  end

  # POST /components
  test "POST /components creates a component" do
    sign_in @user

    assert_api_response :post, 200, body: {name: "Power Plant"} do
      assert_equal "Power Plant", parsed_body["name"]
    end
  end

  test "POST /components returns 401 when not signed in" do
    assert_api_response :post, 401, body: {name: "x"}
  end

  test "POST /components returns 403 for admin without access" do
    sign_in create(:admin_user, resource_access: [])

    assert_api_response :post, 403, body: {name: "x"}
  end

  # GET /components
  test "GET /components lists components" do
    create_list(:component, 2)
    create(:component, name: "CF-227 Badger")
    sign_in @user

    assert_api_response :get, 200 do
      assert_equal 3, parsed_body["items"].count
    end
  end

  # The list shows the angled render beside the store image, and the store
  # image stays the uploaded one rather than falling back to the render.
  test "GET /components carries the angled view without the store image fallback" do
    component = create(:component)
    component.angled_view.attach(io: file_fixture("test.png").open, filename: "angled.png", content_type: "image/png")
    sign_in @user

    assert_api_response :get, 200 do
      media = parsed_body["items"].first["media"]
      assert_match(/angled\.png/, media.dig("angledView", "name"))
      assert_nil media.dig("storeImage", "name")
      assert_not media.key?("topView")
    end
  end

  test "GET /components filters by nameCont query" do
    create_list(:component, 2)
    create(:component, name: "CF-227 Badger")
    sign_in @user

    # On the part of the name a person cannot be called. The two components
    # above are named `Faker::Name.name`, and "Badger" is a surname it draws --
    # the public components test blocked the merge queue on the same trap with
    # "Shields". No Faker name carries digits.
    assert_api_response :get, 200, params: {q: {"nameCont" => "CF-227"}} do
      items = parsed_body["items"]
      assert_equal 1, items.count
      assert_equal "CF-227 Badger", items.first["name"]
    end
  end

  test "GET /components serves a component's temperature model and misfire triggers" do
    create(:component, name: "Tempprobe Hot", heat_connection: {"temperature" => {"overheat_temperature" => 383.0}, "misfire" => {"heat" => 0.8, "min_window" => 45.0}})
    create(:component, name: "Tempprobe Cold")

    sign_in @user

    assert_api_response :get, 200, params: {q: {"nameCont" => "Tempprobe"}} do
      by_name = parsed_body["items"].index_by { |item| item["name"] }

      assert_equal({"overheatTemperature" => 383.0}, by_name["Tempprobe Hot"]["temperature"])
      assert_equal({"heat" => 0.8, "minWindow" => 45.0}, by_name["Tempprobe Hot"]["misfire"])
      assert_not by_name["Tempprobe Cold"].key?("temperature")
    end
  end

  test "GET /components carries the cheapest price of each direction" do
    component = create(:component, name: "CF-227 Badger")
    create(:item_price, item: component, price_type: :buy, price: 3400)
    create(:item_price, item: component, price_type: :sell, price: 5100)
    sign_in @user

    assert_api_response :get, 200 do
      item = parsed_body["items"].first

      assert_in_delta 3400, item["buyPrice"]
      assert_in_delta 5100, item["sellPrice"]
    end
  end

  test "GET /components lists the current build unless asked for every build" do
    create(:component, name: "Still Here")
    create(:component, name: "Dropped", version: "0.0.1-ptu.1")
    create(:component, :without_build, name: "Hand Made", version: nil)
    sign_in @user

    assert_api_response :get, 200 do
      assert_equal ["Still Here"], parsed_body["items"].map { |item| item["name"] }
    end

    assert_api_response :get, 200, params: {q: {"currentVersion" => false}} do
      assert_equal ["Dropped", "Hand Made", "Still Here"], parsed_body["items"].map { |item| item["name"] }.sort
    end
  end

  test "GET /components filters by storeImageBlank" do
    create(:component, :with_store_image, name: "Bulldog")
    create(:component, name: "Salvo")
    sign_in @user

    assert_api_response :get, 200, params: {q: {"storeImageBlank" => true}} do
      assert_equal ["Salvo"], parsed_body["items"].map { |item| item["name"] }
    end

    assert_api_response :get, 200, params: {q: {"storeImageBlank" => false}} do
      assert_equal ["Bulldog"], parsed_body["items"].map { |item| item["name"] }
    end
  end

  test "GET /components filters by a sell price range" do
    cheap = create(:component, name: "Salvo")
    create(:item_price, item: cheap, price_type: :sell, price: 900)
    dear = create(:component, name: "Bulldog")
    create(:item_price, item: dear, price_type: :sell, price: 9000)
    sign_in @user

    assert_api_response :get, 200, params: {q: {"sellPriceLteq" => 1000}} do
      assert_equal ["Salvo"], parsed_body["items"].map { |item| item["name"] }
    end
  end

  test "GET /components paginates with perPage" do
    create_list(:component, 2)
    create(:component, name: "CF-227 Badger")
    sign_in @user

    assert_api_response :get, 200, params: {perPage: 2} do
      assert_equal 2, parsed_body["items"].count
    end
  end

  test "GET /components returns 401 when not signed in" do
    assert_api_response :get, 401
  end

  test "GET /components returns 403 for admin without access" do
    sign_in create(:admin_user, resource_access: [])

    assert_api_response :get, 403
  end

  # DELETE /components/:id
  test "DELETE /components/:id destroys the component" do
    component = create(:component)
    sign_in @user

    assert_api_response :delete, 200, path_params: {id: component.id}
  end

  test "DELETE /components/:id returns 404 for missing id" do
    sign_in @user

    assert_api_response :delete, 404, path_params: {id: SecureRandom.uuid}
  end

  test "DELETE /components/:id returns 401 when not signed in" do
    component = create(:component)

    assert_api_response :delete, 401, path_params: {id: component.id}
  end

  test "DELETE /components/:id returns 403 for admin without access" do
    component = create(:component)
    sign_in create(:admin_user, resource_access: [])

    assert_api_response :delete, 403, path_params: {id: component.id}
  end

  # GET /components/:id
  test "GET /components/:id returns the component" do
    component = create(:component)
    sign_in @user

    assert_api_response :get, 200, path_params: {id: component.id}
  end

  test "GET /components/:id returns 404 for missing id" do
    sign_in @user

    assert_api_response :get, 404, path_params: {id: "5b30f7ab-5c62-4bec-9db7-e187f84f6aeb"}
  end

  test "GET /components/:id returns 401 when not signed in" do
    component = create(:component)

    assert_api_response :get, 401, path_params: {id: component.id}
  end

  test "GET /components/:id returns 403 for admin without access" do
    component = create(:component)
    sign_in create(:admin_user, resource_access: [])

    assert_api_response :get, 403, path_params: {id: component.id}
  end

  # PUT /components/:id
  test "PUT /components/:id updates the component" do
    component = create(:component)
    sign_in @user

    assert_api_response :put, 200, path_params: {id: component.id}, body: {name: "Updated Component"} do
      assert_equal "Updated Component", parsed_body["name"]
    end
  end

  test "PUT /components/:id sets the component type" do
    component = create(:component)
    sign_in @user

    assert_api_response :put, 200, path_params: {id: component.id}, body: {componentType: "QuantumDrive"} do
      assert_equal "QuantumDrive", parsed_body["type"]
    end
  end

  # Plain put rather than the DSL: declaring a 400 here would replace the
  # auto-injected SchemaValidationError response and move the schema.
  test "PUT /components/:id rejects a component type outside the enum" do
    component = create(:component)
    sign_in @user

    put "/admin/api/v1/components/#{component.id}", params: {componentType: "NotAType"}, as: :json

    assert_response :bad_request
  end

  test "PUT /components/:id attaches a store image" do
    component = create(:component)
    sign_in @user

    blob = ActiveStorage::Blob.create_and_upload!(
      io: Rails.root.join("test/fixtures/files/test.png").open,
      filename: "test.png",
      content_type: "image/png"
    )

    assert_api_response :put, 200, path_params: {id: component.id}, body: {storeImage: blob.signed_id} do
      assert parsed_body["media"]["storeImage"]["url"].present?
    end

    assert_predicate component.reload.store_image, :attached?
  end

  test "PUT /components/:id clears the store image" do
    component = create(:component, :with_store_image)
    sign_in @user

    assert_api_response :put, 200, path_params: {id: component.id}, body: {storeImage: nil}

    assert_not_predicate component.reload.store_image, :attached?
  end

  test "PUT /components/:id attaches a view" do
    component = create(:component)
    sign_in @user

    blob = ActiveStorage::Blob.create_and_upload!(
      io: Rails.root.join("test/fixtures/files/test.png").open,
      filename: "test.png",
      content_type: "image/png"
    )

    assert_api_response :put, 200, path_params: {id: component.id}, body: {angledView: blob.signed_id} do
      assert parsed_body["media"]["angledView"]["url"].present?
      # The admin edits the store image itself, so the view never stands in for it.
      assert_nil parsed_body["media"]["storeImage"]
    end

    assert_predicate component.reload.angled_view, :attached?
  end

  test "PUT /components/:id attaches a holo" do
    component = create(:component)
    sign_in @user

    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("glTF"), filename: "holo.glb", content_type: "model/gltf-binary")

    assert_api_response :put, 200, path_params: {id: component.id}, body: {holo: blob.signed_id}

    assert_predicate component.reload.holo, :attached?
  end

  test "PUT /components/:id attaches a textured holo" do
    component = create(:component)
    sign_in @user

    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("glTF"), filename: "holo_textured.glb", content_type: "model/gltf-binary")

    assert_api_response :put, 200, path_params: {id: component.id}, body: {holoTextured: blob.signed_id}

    assert_predicate component.reload.holo_textured, :attached?
  end

  test "PUT /components/:id attaches a module's hull holo" do
    component = create(:component)
    sign_in @user

    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("glTF"), filename: "holo_hull.glb", content_type: "model/gltf-binary")

    assert_api_response :put, 200, path_params: {id: component.id}, body: {holoHull: blob.signed_id} do
      assert_equal "holo_hull.glb", parsed_body["media"]["holoHull"]["name"]
    end

    assert_predicate component.reload.holo_hull, :attached?
  end

  test "GET /components leaves the views out of the list" do
    create(:component)
    sign_in @user

    assert_api_response :get, 200, api_path: "/components" do
      assert_not parsed_body["items"].first["media"].key?("angledView")
    end
  end

  test "PUT /components/:id returns 404 for missing id" do
    sign_in @user

    assert_api_response :put, 404, path_params: {id: SecureRandom.uuid}, body: {name: "x"}
  end

  test "PUT /components/:id returns 401 when not signed in" do
    component = create(:component)

    assert_api_response :put, 401, path_params: {id: component.id}, body: {name: "x"}
  end

  test "PUT /components/:id returns 403 for admin without access" do
    component = create(:component)
    sign_in create(:admin_user, resource_access: [])

    assert_api_response :put, 403, path_params: {id: component.id}, body: {name: "x"}
  end
end
