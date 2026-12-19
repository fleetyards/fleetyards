# frozen_string_literal: true

require "test_helper"
require "support/modular_hull_helper"

module Maintenance
  class ConvertModularHullsTaskTest < ActiveSupport::TestCase
    include ModularHullHelper

    setup do
      @user = create(:user)
      @mpuv = create(:model, name: "MPUV")
      @cargo = create(:model, name: "MPUV Cargo")
      @personnel = create(:model, name: "MPUV Personnel")
      @modules = create_mpuv_modules(@mpuv)
    end

    private def owned(model, **attributes)
      create(:vehicle, user: @user, model:, wanted: false, **attributes)
    end

    private def run_task
      task = ConvertModularHullsTask.new
      task.collection.to_a.each { |vehicle| task.process(vehicle) }
    end

    test "turns each old ship into the hull with its module, and keeps the rest" do
      group = create(:hangar_group, user: @user)
      cargo = owned(@cargo, name: "Stevedore", rsi_pledge_id: "1", rsi_pledge_name: "Standalone Ship - MPUV Cargo")
      TaskForce.create!(vehicle: cargo, hangar_group: group)
      personnel = owned(@personnel, bought_via: :ingame)
      tractor = owned(@mpuv)

      run_task

      [[cargo, "1C"], [personnel, "1P"], [tractor, "1T"]].each do |vehicle, variant|
        assert_equal @mpuv, vehicle.reload.model
        assert_equal [@modules[variant]], vehicle.model_modules.to_a
      end
      assert_equal ["Stevedore", "1", "Standalone Ship - MPUV Cargo", [group]],
        [cargo.name, cargo.rsi_pledge_id, cargo.rsi_pledge_name, cargo.hangar_groups.to_a]
      assert_predicate personnel, :bought_via_ingame?
    end

    test "gives a hull the module its pledge lists" do
      vehicle = owned(@mpuv, rsi_pledge_id: "1")
      create(:hangar_pledge_item, user: @user, kind: "ship_component", name: "MPUV-1C Module", rsi_pledge_id: "1")

      run_task

      assert_equal [@modules["1C"]], vehicle.reload.model_modules.to_a
    end

    test "moves an owned paint to the hull's paint of the same name" do
      hazard = create(:model_paint, model: @cargo, name: "Hazard")
      hull_hazard = create(:model_paint, model: @mpuv, name: "Hazard")
      vehicle = owned(@cargo)
      vehicle.vehicle_paints.create!(model_paint: hazard, rsi_pledge_id: "7")

      run_task

      assert_equal [[hull_hazard.id, "7"]], vehicle.reload.vehicle_paints.pluck(:model_paint_id, :rsi_pledge_id)
    end

    test "keeps a plan to melt the ship from reading it as changed" do
      vehicle = owned(@cargo)
      melt = create(:hangar_plan_melt, hangar_plan: create(:hangar_plan, user: @user), vehicle:)

      run_task

      assert_equal @mpuv.id, melt.reload.model_id
    end

    test "has nothing left to do after a run, and leaves wishlisted ships and loaners alone" do
      owned(@cargo)
      owned(@mpuv)
      wished = create(:vehicle, user: @user, model: @cargo, wanted: true)
      loaner = owned(@personnel, loaner: true)

      run_task

      assert_equal 0, ConvertModularHullsTask.new.count
      assert_equal @cargo, wished.reload.model
      assert_equal @personnel, loaner.reload.model
    end

    test "refuses to run before the live build has every module" do
      vehicle = owned(@cargo)
      ModelModuleBuild.where(model_module: @modules["1T"]).delete_all

      assert_raises(ConvertModularHullsTask::NotLive) { run_task }
      assert_equal @cargo, vehicle.reload.model
    end
  end
end
