# frozen_string_literal: true

require "test_helper"

class VehicleLoadoutPaintTest < ActiveSupport::TestCase
  setup do
    @model = create(:model, production_status: "flight-ready")
    @vehicle = create(:vehicle, model: @model)
    @paint = create(:model_paint, :with_store_image, model: @model)
  end

  def fly(**attributes)
    create(:vehicle_loadout, :fleetyards, :active, vehicle: @vehicle, model_paint: @paint, **attributes)
  end

  test "a loadout takes a paint of its ship, whether or not the owner has it" do
    assert_predicate build(:vehicle_loadout, :fleetyards, vehicle: @vehicle, model_paint: @paint), :valid?

    foreign = build(:vehicle_loadout, :fleetyards, vehicle: @vehicle, model_paint: create(:model_paint))
    assert_not foreign.valid?
    assert foreign.errors.added?(:model_paint, :not_this_ship)
  end

  test "a paint that does not exist is refused" do
    loadout = build(:vehicle_loadout, :fleetyards, vehicle: @vehicle, model_paint_id: SecureRandom.uuid)

    assert_not loadout.valid?
    assert loadout.errors.added?(:model_paint, :not_this_ship)
  end

  test "a linked build takes no paint" do
    loadout = build(:vehicle_loadout, vehicle: @vehicle, model_paint: @paint)

    assert_not loadout.valid?
    assert loadout.errors.added?(:model_paint, :not_fleetyards)
  end

  test "a ship wears its loadout's paint over the one picked for it, which comes back when it stops flying it" do
    own = create(:model_paint, :with_store_image, model: @model)
    VehiclePaint.create!(vehicle: @vehicle, model_paint: own)
    @vehicle.update!(picture: own)

    fly
    assert_equal @paint, @vehicle.reload.display_image.record

    @vehicle.update!(active_loadout: nil)
    assert_equal own, @vehicle.reload.display_image.record
    assert_equal [own], @vehicle.model_paints
  end

  test "a picture of the owner's own stays over the loadout's paint" do
    @vehicle.image.attach(Rack::Test::UploadedFile.new(Rails.root.join("test/fixtures/files/ship.jpg"), "image/jpeg"))
    fly

    assert_equal @vehicle, @vehicle.reload.display_image.record
  end

  test "others do not see the paint of a private loadout" do
    loadout = fly(public: false)
    assert_nil @vehicle.reload.display_image(public_only: true)

    loadout.update!(public: true)
    assert_equal @paint, @vehicle.reload.display_image(public_only: true).record
  end

  test "a paint deleted leaves the loadout without one, and refreshes the ship" do
    loadout = fly
    @vehicle.update_columns(updated_at: 1.day.ago)

    @paint.destroy!

    assert_nil loadout.reload.model_paint_id
    assert_operator @vehicle.reload.updated_at, :>, 1.minute.ago
  end
end
