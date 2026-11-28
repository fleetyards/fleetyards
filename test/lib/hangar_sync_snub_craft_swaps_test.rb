# frozen_string_literal: true

require "test_helper"

class HangarSyncSnubCraftSwapsTest < ActiveSupport::TestCase
  setup do
    @user = create(:user)
    @c8 = create(:model, name: "C8 Pisces")
    @c8x = create(:model, name: "C8X Pisces Expedition")
    @ursa = create(:model, name: "Ursa")
    @carrack = create(:model, name: "Carrack").tap { |m| m.snub_crafts << [@c8, @ursa] }
  end

  test "a Carrack sold with the C8X bundles the C8X in place of the C8" do
    sync([{id: "1", name: "Carrack with Pisces Expedition", type: "ship"}])

    vehicle = @user.vehicles.find_by!(rsi_pledge_id: "1", model: @carrack)
    assert_equal [@c8x.id, @ursa.id].sort, bundled_model_ids(vehicle).sort
  end

  test "a re-sync swaps the C8 a Carrack sold with the C8X already bundled" do
    vehicle = create(:vehicle, user: @user, model: @carrack, rsi_pledge_id: "1")
    assert_includes bundled_model_ids(vehicle), @c8.id

    sync([{id: "1", name: "Carrack with Pisces Expedition", type: "ship"}])

    assert_equal [@c8x.id, @ursa.id].sort, bundled_model_ids(vehicle).sort
  end

  test "a Carrack Expedition sold with the C8X is a painted Carrack bundling the C8X" do
    paint = create(:model_paint, model: @carrack, name: "Carrack Expedition")

    sync([{id: "1", name: "Carrack Expedition with Pisces Expedition", type: "ship"}])

    vehicle = @user.vehicles.find_by!(rsi_pledge_id: "1", model: @carrack)
    assert_equal [paint.id], vehicle.model_paint_ids
    assert_equal [@c8x.id, @ursa.id].sort, bundled_model_ids(vehicle).sort
  end

  test "a plain Carrack keeps the C8" do
    sync([{id: "1", name: "Carrack", type: "ship"}])

    vehicle = @user.vehicles.find_by!(rsi_pledge_id: "1")
    assert_equal [@c8.id, @ursa.id].sort, bundled_model_ids(vehicle).sort
  end

  private def bundled_model_ids(vehicle)
    Vehicle.where(bundled: true, vehicle_id: vehicle.id).pluck(:model_id)
  end

  private def sync(items)
    HangarSync.new(items).run(@user.id)
  end
end
