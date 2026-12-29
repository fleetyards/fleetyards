# frozen_string_literal: true

require "test_helper"

class HangarSyncPaintPictureTest < ActiveSupport::TestCase
  setup do
    @user = create(:user)
    @mole = create(:model, name: "MOLE")
    @carbon = create(:model_paint, :with_store_image, model: @mole, name: "Carbon", rsi_name: "Argo Mole Carbon Edition")
  end

  test "a new ship shows the paint its pledge came in" do
    sync

    assert_equal @carbon, @user.vehicles.sole.picture
  end

  test "a ship already bound to the pledge takes the picture of a paint new to it" do
    vehicle = create_ship

    sync

    assert_equal @carbon, vehicle.reload.picture
    assert_equal [@carbon.id], vehicle.model_paint_ids
  end

  test "a cleared picture stays cleared on the next sync" do
    vehicle = create_ship
    sync
    vehicle.reload.update!(picture: nil)

    sync

    assert_nil vehicle.reload.picture
  end

  test "a picked picture is kept" do
    talus = create(:model_paint, :with_store_image, model: @mole, name: "Talus")
    vehicle = create_ship(picture: talus)

    sync

    assert_equal talus, vehicle.reload.picture
    assert_equal [@carbon.id], vehicle.model_paint_ids
  end

  test "an uploaded picture is kept" do
    vehicle = create_ship
    vehicle.image.attach(io: file_fixture("test.png").open, filename: "test.png", content_type: "image/png")

    sync

    assert_nil vehicle.reload.picture
    assert_predicate vehicle.image, :attached?
  end

  test "a paint without a store image is recorded without a picture" do
    @carbon.store_image.purge
    vehicle = create_ship

    sync

    assert_nil vehicle.reload.picture
    assert_equal [@carbon.id], vehicle.model_paint_ids
  end

  private def create_ship(**attributes)
    create(:vehicle, user: @user, model: @mole, rsi_pledge_id: "1", bought_via: :pledge_store, **attributes)
  end

  private def sync
    HangarSync.new([{id: "1", name: "Argo Mole - Carbon Edition", type: "ship"}]).run(@user.id)
  end
end
