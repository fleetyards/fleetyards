# frozen_string_literal: true

require "test_helper"

# A loadout is written one save at a time by its own controller, so unlike
# modules and upgrades -- destroyed and recreated wholesale on every PATCH --
# every version here is a change somebody chose to make.
class VehicleLoadoutVersioningTest < ActiveSupport::TestCase
  setup do
    @vehicle = create(:vehicle, model: create(:model, production_status: "flight-ready"))
  end

  def versions_for(loadout)
    PaperTrail::Version.where(item_type: "VehicleLoadout", item_id: loadout.id)
  end

  test "creating and renaming a loadout each record a version" do
    loadout = @vehicle.loadouts.create!(url: "https://www.erkul.games/loadout/abc")

    assert_equal ["create"], versions_for(loadout).pluck(:event)

    assert_difference -> { versions_for(loadout).count }, 1 do
      loadout.update!(name: "Bounty fit")
    end

    assert_equal "Bounty fit",
      versions_for(loadout).order(created_at: :desc).first.changeset["name"].last
  end

  test "a deleted loadout keeps no versions" do
    loadout = @vehicle.loadouts.create!(url: "https://www.erkul.games/loadout/abc")
    loadout.update!(name: "Bounty fit")

    loadout.destroy!

    assert_empty versions_for(loadout)
  end

  test "destroying the ship keeps the loadout, and the account takes it with its versions" do
    loadout = @vehicle.loadouts.create!(url: "https://www.erkul.games/loadout/abc")
    @vehicle.update!(active_loadout: loadout)
    loadout.update!(name: "Bounty fit")

    @vehicle.destroy!

    assert VehicleLoadout.exists?(loadout.id)

    @vehicle.user.destroy!

    assert_not VehicleLoadout.exists?(loadout.id)
    assert_empty versions_for(loadout),
      "a build the owner named would outlive the account it belonged to"
  end

  test "a model deleted takes the loadouts kept for it" do
    loadout = @vehicle.loadouts.create!(url: "https://www.erkul.games/loadout/abc")

    @vehicle.model.destroy!

    assert_not VehicleLoadout.exists?(loadout.id)
  end

  test "switching the loadout a ship flies is recorded on the ship" do
    first = @vehicle.loadouts.create!(url: "https://www.erkul.games/loadout/one")
    @vehicle.update!(active_loadout: first)
    second = @vehicle.loadouts.create!(url: "https://www.erkul.games/loadout/two")

    @vehicle.update!(active_loadout: second)

    changeset = PaperTrail::Version.where(item_type: "Vehicle", item_id: @vehicle.id).order(:created_at).last.changeset
    assert_equal [first.id, second.id], changeset["active_loadout_id"]
    assert_empty versions_for(first).where(event: "update")
  end

  test "the vehicle touch it causes records no vehicle version" do
    loadout = @vehicle.loadouts.create!(url: "https://www.erkul.games/loadout/def")
    @vehicle.update!(active_loadout: loadout)

    assert_no_difference -> { PaperTrail::Version.where(item_type: "Vehicle", item_id: @vehicle.id).count } do
      loadout.update!(name: "Renamed")
    end
  end
end
