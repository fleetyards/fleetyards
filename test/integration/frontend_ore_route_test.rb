# frozen_string_literal: true

require "test_helper"

class FrontendOreRouteTest < ActionDispatch::IntegrationTest
  test "GET catalogue/ores/:slug reaches the action that sets the meta tags" do
    recognized = Rails.application.routes.recognize_path("/catalogue/ores/gold-ore")

    assert_equal "frontend/base", recognized[:controller]
    assert_equal "ore", recognized[:action]
    assert_equal "gold-ore", recognized[:slug]
  end
end
