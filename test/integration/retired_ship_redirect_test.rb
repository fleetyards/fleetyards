# frozen_string_literal: true

require "test_helper"
require "support/modular_hull_helper"

class RetiredShipRedirectTest < ActionDispatch::IntegrationTest
  include ModularHullHelper

  setup do
    ViteRuby.instance.stubs(:dev_server_running?).returns(true)

    @mpuv = create(:model, name: "MPUV")
    @cargo = create(:model, name: "MPUV Cargo")
    @cargo.update_columns(legacy_slug: "mpuv-cargo")
    create(:model, name: "MPUV Personnel")
    create_mpuv_modules(@mpuv)
  end

  test "the links of a hidden ship lead to the hull that replaced it" do
    @cargo.update!(hidden: true)

    [@cargo.slug, "mpuv-cargo"].each do |slug|
      get "/ships/#{slug}"

      assert_response :moved_permanently
      assert_equal "/ships/#{@mpuv.slug}", URI(response.location).path.chomp("/")

      get "/api/v1/models/#{slug}"

      assert_response :moved_permanently
      assert_equal "/api/v1/models/#{@mpuv.slug}", URI(response.location).path.chomp("/")
    end
  end

  test "a ship still listed keeps its page" do
    get "/ships/#{@cargo.slug}"

    assert_response :ok
  end

  test "any other hidden ship is still not found" do
    get "/api/v1/models/#{create(:model, hidden: true).slug}"

    assert_response :not_found
  end
end
