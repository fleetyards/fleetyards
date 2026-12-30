# frozen_string_literal: true

require "test_helper"

class Oauth::AuthorizeHostTest < ActionDispatch::IntegrationTest
  QUERY = "client_id=abc&redirect_uri=https%3A%2F%2Fexample.com%2Fcallback&scope=public%20fleet%3Aread&state=xyz"
  HTML = {"Accept" => "text/html"}.freeze
  JSON_ONLY = {"Accept" => "application/json"}.freeze

  test "serves the consent page on the frontend host" do
    recognized = Rails.application.routes.recognize_path("#{FRONTEND_ENDPOINT}/oauth/authorize")

    assert_equal({controller: "frontend/base", action: "index"}, recognized.except(:host))
  end

  test "does not serve the consent page or its data on another subdomain" do
    [HTML, JSON_ONLY].each do |headers|
      get "http://admin.fleetyards.test/oauth/authorize?#{QUERY}", headers: headers

      assert_response :not_found
    end
  end

  test "sends the API to the consent page with the query untouched" do
    get "/api/oauth/authorize?#{QUERY}", headers: HTML

    assert_response :found
    assert_equal "#{FRONTEND_ENDPOINT}/oauth/authorize/?#{QUERY}", response.location
  end
end
