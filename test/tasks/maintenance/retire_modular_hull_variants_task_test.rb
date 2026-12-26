# frozen_string_literal: true

require "test_helper"
require "support/modular_hull_helper"

module Maintenance
  class RetireModularHullVariantsTaskTest < ActiveSupport::TestCase
    include ModularHullHelper

    setup do
      @user = create(:user)
      @mpuv = create(:model, name: "MPUV", rsi_id: 268)
      @cargo = create(:model, name: "MPUV Cargo", rsi_id: 114)
      @personnel = create(:model, name: "MPUV Personnel", rsi_id: 113)
      @modules = create_mpuv_modules(@mpuv)
    end

    private def run_task
      run = MaintenanceTasks::Run.create!(task_name: "Maintenance::RetireModularHullVariantsTask")
      MaintenanceTasks::TaskJob.perform_now(run)
      run.reload
    end

    test "hides the old ships and leaves the hull listed" do
      assert_predicate run_task, :succeeded?

      assert_equal [false, true, true], [@mpuv, @cargo, @personnel].map { |model| model.reload.hidden }
    end

    test "turns wishlisted ships into the hull with their module, still on the wishlist" do
      wished = create(:vehicle, user: @user, model: @cargo, wanted: true, sale_notify: true, name: "Stevedore")
      other = create(:vehicle, user: @user, model: @personnel, wanted: true)
      hull = create(:vehicle, user: @user, model: @mpuv, wanted: true)

      run_task

      wished.reload
      assert_equal [@mpuv, [@modules["1C"]], true, true, "Stevedore"],
        [wished.model, wished.model_modules.to_a, wished.wanted, wished.sale_notify, wished.name]
      assert_equal [@mpuv, [@modules["1P"]]], [other.reload.model, other.model_modules.to_a]
      assert_empty hull.reload.model_modules
    end

    test "a bigger ship carries the hull instead, once" do
      idris = create(:model, name: "Idris-M")
      ModelSnubCraft.create!(model: idris, snub_craft: @personnel)
      parent = create(:vehicle, user: @user, model: idris, wanted: false)
      carried = Vehicle.find_by!(vehicle_id: parent.id, bundled: true)

      run_task
      Vehicle.find(parent.id).update!(name: "Flagship")

      assert_equal [@mpuv], idris.reload.snub_crafts.to_a
      assert_equal [carried], Vehicle.where(vehicle_id: parent.id, bundled: true).to_a
      assert_equal [@mpuv, [@modules["1P"]]], [carried.reload.model, carried.model_modules.to_a]
    end

    test "a bigger ship added later carries the hull with the old ship's module" do
      idris = create(:model, name: "Idris-M")
      javelin = create(:model, name: "Javelin")
      ModelSnubCraft.create!(model: idris, snub_craft: @personnel)
      ModelSnubCraft.create!(model: javelin, snub_craft: @cargo)
      ModelSnubCraft.create!(model: javelin, snub_craft: @mpuv)

      run_task

      carried = [idris, javelin].map do |model|
        parent = create(:vehicle, user: @user, model: model.reload, wanted: false)
        Vehicle.where(vehicle_id: parent.id, bundled: true).map { |vehicle| [vehicle.model, vehicle.model_modules.to_a] }
      end
      assert_equal [[[@mpuv, [@modules["1P"]]]], [[@mpuv, [@modules["1C"]]]]], carried
    end

    test "points buy-back upgrades at the hull" do
      pledge = create(:buyback_pledge, user: @user, kind: "upgrade", upgrade_from_ship_id: 1, upgrade_to_ship_id: 114)

      run_task

      assert_equal [1, 268], pledge.reload.values_at(:upgrade_from_ship_id, :upgrade_to_ship_id)
    end

    test "leaves loaners to the loaner sync, and has nothing left after a run" do
      create(:vehicle, user: @user, model: @cargo, wanted: true)
      loaner = create(:vehicle, user: @user, model: @personnel, loaner: true)

      run_task

      assert_equal @personnel, loaner.reload.model
      assert_equal 0, RetireModularHullVariantsTask.new.count
    end

    test "changes nothing before the live build has every module" do
      wished = create(:vehicle, user: @user, model: @cargo, wanted: true)
      ModelModuleBuild.where(model_module: @modules["1T"]).delete_all

      run = run_task

      assert_equal ["errored", "Maintenance::ConvertModularHullsTask::NotLive"], [run.status, run.error_class]
      assert_not_predicate @cargo.reload, :hidden?
      assert_equal @cargo, wished.reload.model
    end
  end
end
