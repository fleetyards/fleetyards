# frozen_string_literal: true

require "test_helper"

class FrontendOverlayPreviewTest < ActionDispatch::IntegrationTest
  setup do
    ViteRuby.instance.stubs(:dev_server_running?).returns(true)
  end

  test "a link to the overlay page previews with its own title and description" do
    get "/overlay/"

    assert_response :success
    assert_includes meta("og:title"), I18n.t("title.frontend.overlay")
    assert_includes meta("og:description"), I18n.t("meta.overlay.description")
  end

  private def meta(property)
    CGI.unescapeHTML(response.body[/<meta property="#{property}" content="([^"]*)"/, 1].to_s)
  end
end
