# frozen_string_literal: true

require "test_helper"
require Rails.root.join("db/data/20270102120000_merge_ironclad_best_in_show_paint.rb")

class MergeIroncladBestInShowPaintTest < ActiveSupport::TestCase
  test "moves owners and the game-file link to the paint that is kept" do
    ironclad = create(:model, name: "Ironclad")
    component = create(:component, category: "paints", name: "Ironclad Assault 2956 Best In Show Livery")
    kept = create(:model_paint, model: ironclad, name: "2956 Best in Show", component: nil)
    duplicate = create(:model_paint, model: ironclad, name: "Assault 2956 Best In Show", component:)
    vehicle = create(:vehicle, model: ironclad)
    VehiclePaint.create!(vehicle:, model_paint: duplicate)

    MergeIroncladBestInShowPaint.new.up

    assert_equal [kept.id], ironclad.reload.paints.pluck(:id)
    assert_equal [kept.id], vehicle.reload.model_paint_ids
    assert_equal component, kept.reload.component
  end

  test "does nothing where the duplicate is gone" do
    ironclad = create(:model, name: "Ironclad")
    kept = create(:model_paint, model: ironclad, name: "2956 Best in Show")

    MergeIroncladBestInShowPaint.new.up

    assert_equal [kept.id], ironclad.reload.paints.pluck(:id)
  end
end
