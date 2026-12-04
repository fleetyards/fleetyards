# frozen_string_literal: true

require "test_helper"

module GameSync
  class LocationResolverTest < ActiveSupport::TestCase
    setup do
      @stanton = create(:location, name: "Stanton", kind: "system")
      @hurston = create(:location, name: "Hurston", kind: "planet", parent: @stanton)
      @lorville = create(:location, name: "Lorville", kind: "city", parent: @hurston)
      @resolver = LocationResolver.new(scope: Location.all)
    end

    def place(leaf, *hierarchy)
      {**leaf, hierarchy: [*hierarchy, leaf]}
    end

    test "resolves a place by its starmap record GUID" do
      result = @resolver.resolve(place({id: @lorville.sc_refs.first, display_name: "Somewhere"}))

      assert_equal @lorville, result.location
      assert_empty result.unmatched
    end

    test "resolves a place by its key" do
      result = @resolver.resolve(place({id: @lorville.sc_key.downcase, display_name: nil}))

      assert_equal @lorville, result.location
    end

    test "falls back to the most specific level it knows and reports the rest" do
      leaf = {id: "hangar-guid", display_name: "Teasa Spaceport Hangar 04"}
      result = @resolver.resolve(place(leaf, {id: "s", display_name: "Stanton"}, {id: "h", display_name: "Hurston"}, {id: "l", display_name: "Lorville"}))

      assert_equal @lorville, result.location
      assert_equal [leaf], result.unmatched
    end

    test "tells places of the same name apart by the names above them" do
      crusader = create(:location, name: "Crusader", kind: "planet", parent: @stanton)
      on_crusader = create(:location, name: "Shared Outpost", kind: "outpost", parent: crusader)
      create(:location, name: "Shared Outpost", kind: "outpost", parent: @hurston)

      result = @resolver.resolve(place({id: "x", display_name: "Shared Outpost"}, {id: "c", display_name: "Crusader"}))

      assert_equal on_crusader, result.location
    end

    test "reports every level when nothing is known" do
      result = @resolver.resolve(place({id: "a", display_name: "Nowhere"}, {id: "b", display_name: "Nyx"}))

      assert_nil result.location
      assert_equal [{id: "a", display_name: "Nowhere"}, {id: "b", display_name: "Nyx"}], result.unmatched
    end
  end
end
