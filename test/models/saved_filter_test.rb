# frozen_string_literal: true

require "test_helper"

class SavedFilterTest < ActiveSupport::TestCase
  test "a trailing slash is dropped from the path, the root path is kept" do
    assert_equal "/hangar", create(:saved_filter, path: " /hangar// ").path
    assert_equal "/", create(:saved_filter, path: "/").path
  end

  test "the leading question mark is dropped from the query" do
    assert_equal "nameCont=Arrow", create(:saved_filter, query: "?nameCont=Arrow").query
  end

  test "a missing query is stored empty" do
    assert_equal "", create(:saved_filter, query: nil).query
  end

  test "the path has to be a bare list path" do
    ["hangar", "/hangar?x=1", "/hangar#top", "/han gar"].each do |path|
      assert_not build(:saved_filter, path:).valid?, path
    end
  end

  test "deleting a user deletes their filters" do
    filter = create(:saved_filter)

    filter.user.destroy!

    assert_not SavedFilter.exists?(filter.id)
  end
end
