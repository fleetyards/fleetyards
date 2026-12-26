# frozen_string_literal: true

require "test_helper"
require Rails.root.join("db/data/20261216200100_backfill_model_build_cargo.rb")

class BackfillModelBuildCargoTest < ActiveSupport::TestCase
  def run_migration
    ActiveRecord::Migration.suppress_messages { BackfillModelBuildCargo.new.up }
  end

  test "a build's hull cargo is what its holds take, and none without holds" do
    held = create(:model_build, cargo_holds: [{"capacity" => 16}, {"capacity" => 2.5}])
    empty = create(:model_build, cargo_holds: nil)

    run_migration

    assert_in_delta 18.5, held.reload.cargo
    assert_in_delta 0.0, empty.reload.cargo
  end

  test "a grid a fitted module carried is left to the module" do
    build = create(:model_build, cargo_holds: [
      {"name" => "hardpoint_cargogrid", "capacity" => 2},
      {"name" => "hardpoint_module-hardpoint_cargogrid", "capacity" => 16},
      {"name" => "hardpoint_door_rear-hardpoint_cargo_grid_lift", "capacity" => 4}
    ])
    slot = create(:hardpoint, parent: build.model, source: :game_files, sc_name: "hardpoint_module",
      component: create(:component, component_type: "Module", category: "module"))
    HardpointBuild.where(hardpoint: slot).update_all(environment: build.environment, version: build.version)
    create(:hardpoint, parent: build.model, source: :game_files, sc_name: "hardpoint_door_rear",
      component: create(:component, component_type: "Door"))

    run_migration

    assert_in_delta 6.0, build.reload.cargo
  end

  test "a build with a hull figure keeps it" do
    build = create(:model_build, cargo: 4.0, cargo_holds: [{"capacity" => 16}])

    run_migration

    assert_in_delta 4.0, build.reload.cargo
  end

  test "a backfilled build moves on, so payloads cached on it are rendered again" do
    build = create(:model_build, cargo_holds: [{"capacity" => 16}])
    build.update_column(:updated_at, 1.day.ago)

    run_migration

    assert_operator build.reload.updated_at, :>, 1.minute.ago
  end
end
