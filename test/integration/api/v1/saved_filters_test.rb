# frozen_string_literal: true

require "openapi_helper"

class Api::V1::SavedFiltersTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  READ_SECURITY = [
    {SessionCookie: []},
    {Oauth2: ["hangar", "hangar:read"]},
    {OpenId: ["hangar", "hangar:read"]}
  ].freeze

  WRITE_SECURITY = [
    {SessionCookie: []},
    {Oauth2: ["hangar", "hangar:write"]},
    {OpenId: ["hangar", "hangar:write"]}
  ].freeze

  api_path "/saved-filters" do
    get("Saved Filters") do
      operationId "savedFilters"
      tags "SavedFilters"
      produces "application/json"
      security READ_SECURITY

      parameter name: "path", in: :query, schema: {type: :string}, required: false,
        description: "Only the filters saved for this list"

      response(200, "successful") { schema ::V1::Schemas::SavedFilters::SavedFiltersList }
      response(401, "unauthorized") { schema ::Shared::V1::Schemas::StandardError }
    end

    post("Create Saved Filter") do
      operationId "createSavedFilter"
      tags "SavedFilters"
      consumes "application/json"
      produces "application/json"
      security WRITE_SECURITY

      request_body required: true, schema: ::V1::Schemas::Inputs::SavedFilterCreateInput

      response(201, "successful") { schema ::V1::Schemas::SavedFilters::SavedFilter }
      response(400, "validation error") { schema ::Shared::V1::Schemas::ValidationError }
      response(401, "unauthorized") { schema ::Shared::V1::Schemas::StandardError }
    end
  end

  api_path "/saved-filters/{id}" do
    parameter name: "id", in: :path, schema: {type: :string, format: :uuid}, required: true

    put("Update Saved Filter") do
      operationId "updateSavedFilter"
      tags "SavedFilters"
      consumes "application/json"
      produces "application/json"
      security WRITE_SECURITY

      request_body required: true, schema: ::V1::Schemas::Inputs::SavedFilterUpdateInput

      response(200, "successful") { schema ::V1::Schemas::SavedFilters::SavedFilter }
      response(400, "validation error") { schema ::Shared::V1::Schemas::ValidationError }
      response(404, "not found") { schema ::Shared::V1::Schemas::StandardError }
    end

    delete("Delete Saved Filter") do
      operationId "destroySavedFilter"
      tags "SavedFilters"
      produces "application/json"
      security WRITE_SECURITY

      response(200, "successful") { schema ::V1::Schemas::SuccessResponse }
      response(404, "not found") { schema ::Shared::V1::Schemas::StandardError }
    end
  end

  setup do
    @user = create(:user)
  end

  test "POST keeps the query exactly as the list wrote it" do
    sign_in @user

    post "/api/v1/saved-filters",
      params: {path: "/hangar/", name: "Combat", query: "?manufacturerIn=rsi&manufacturerIn=anvl&nameCont=Gladius&s=name+asc"},
      as: :json

    assert_response :created
    body = response.parsed_body
    assert_equal "/hangar", body["path"]
    assert_equal "Combat", body["name"]
    assert_equal "manufacturerIn=rsi&manufacturerIn=anvl&nameCont=Gladius&s=name+asc", body["query"]
  end

  test "GET lists only the filters of the asked list" do
    hangar = create(:saved_filter, user: @user, path: "/hangar", name: "B")
    other_hangar = create(:saved_filter, user: @user, path: "/hangar", name: "A")
    create(:saved_filter, user: @user, path: "/ships")
    sign_in @user

    get "/api/v1/saved-filters", params: {path: "/hangar/"}

    assert_response :ok
    assert_equal [other_hangar.id, hangar.id], response.parsed_body.map { |filter| filter["id"] }
  end

  test "a name is unique per list, not across lists" do
    create(:saved_filter, user: @user, path: "/hangar", name: "Combat")
    sign_in @user

    post "/api/v1/saved-filters", params: {path: "/hangar", name: "Combat", query: ""}, as: :json
    assert_response :bad_request

    post "/api/v1/saved-filters", params: {path: "/ships", name: "Combat", query: ""}, as: :json
    assert_response :created
  end

  test "POST rejects a path that is not a list path" do
    sign_in @user

    post "/api/v1/saved-filters", params: {path: "hangar?x=1", name: "Odd", query: ""}, as: :json

    assert_response :bad_request
  end

  test "a user can hold at most the limit of saved filters" do
    create_list(:saved_filter, SavedFilter::MAX_PER_USER, user: @user)
    sign_in @user

    post "/api/v1/saved-filters", params: {path: "/hangar", name: "One more", query: ""}, as: :json

    assert_response :bad_request
    assert_match "50", response.parsed_body["errors"].to_s
  end

  test "PUT renames and replaces the query but keeps the list" do
    filter = create(:saved_filter, user: @user)
    sign_in @user

    put "/api/v1/saved-filters/#{filter.id}", params: {name: "Renamed", query: "nameCont=Arrow"}, as: :json

    assert_response :ok
    filter.reload
    assert_equal "Renamed", filter.name
    assert_equal "nameCont=Arrow", filter.query
    assert_equal "/hangar", filter.path
  end

  test "DELETE removes the filter" do
    filter = create(:saved_filter, user: @user)
    sign_in @user

    delete "/api/v1/saved-filters/#{filter.id}"

    assert_response :ok
    assert_not SavedFilter.exists?(filter.id)
  end

  test "a user only reaches their own filters" do
    other = create(:saved_filter)
    mine = create(:saved_filter, user: @user)
    sign_in @user

    get "/api/v1/saved-filters"
    assert_equal [mine.id], response.parsed_body.map { |filter| filter["id"] }

    put "/api/v1/saved-filters/#{other.id}", params: {name: "Mine now"}, as: :json
    assert_response :not_found

    delete "/api/v1/saved-filters/#{other.id}"
    assert_response :not_found
    assert SavedFilter.exists?(other.id)
  end

  test "a token with the hangar scope reads and writes" do
    get "/api/v1/saved-filters", headers: oauth_headers_for(@user, scopes: "hangar")
    assert_response :ok

    post "/api/v1/saved-filters",
      params: {path: "/hangar", name: "Via token", query: ""},
      headers: oauth_headers_for(@user, scopes: "hangar:write"),
      as: :json
    assert_response :created
  end

  test "a token without the hangar scope is refused" do
    get "/api/v1/saved-filters", headers: oauth_headers_for(@user, scopes: "fleet")

    assert_response :unauthorized
  end

  test "signed out gets a 401" do
    get "/api/v1/saved-filters"

    assert_response :unauthorized
  end
end
