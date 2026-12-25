# frozen_string_literal: true

require "test_helper"

class SystemLoadoutTest < ActiveSupport::TestCase
  setup do
    @vehicle = create(:vehicle, model: create(:model, production_status: "flight-ready"))
    @loadout = create(:vehicle_loadout, :system, model: @vehicle.model)
  end

  test "any ship of its model can fly it" do
    @vehicle.update!(active_loadout: @loadout)

    assert_equal @loadout, @vehicle.reload.active_loadout
  end

  test "a ship of another model cannot fly it" do
    other = create(:vehicle, model: create(:model, production_status: "flight-ready"))

    assert_not other.update(active_loadout: @loadout)
    assert other.errors.of_kind?(:active_loadout, :not_this_ship)
  end

  test "somebody else's loadout still cannot be flown" do
    foreign = create(:vehicle_loadout, model: @vehicle.model)

    assert_not @vehicle.update(active_loadout: foreign)
  end

  test "has no owner, and a player's loadout needs one" do
    assert_not build(:vehicle_loadout, :system, model: @vehicle.model, user: create(:user)).valid?

    unowned = build(:vehicle_loadout, model: @vehicle.model, user: nil)
    assert_not unowned.valid?
    assert unowned.errors.of_kind?(:user, :blank)
  end

  test "is nobody's to read as theirs or to manage" do
    user = @vehicle.user

    assert_not VehicleLoadoutPolicy.new(@loadout, user:).apply(:manage?)
    assert_empty user.vehicle_loadouts
    assert_empty @vehicle.loadouts
  end

  test "records no versions, as nobody chose its changes" do
    @loadout.update!(name: "Renamed")

    assert_empty PaperTrail::Version.where(item_type: "VehicleLoadout", item_id: @loadout.id)
  end

  test "stays when an account flying it goes" do
    @vehicle.update!(active_loadout: @loadout)

    @vehicle.user.destroy!

    assert VehicleLoadout.exists?(@loadout.id)
  end
end
