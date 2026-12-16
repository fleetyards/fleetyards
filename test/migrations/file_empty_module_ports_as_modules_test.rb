# frozen_string_literal: true

require "test_helper"
require Rails.root.join("db/data/20261217090000_file_empty_module_ports_as_modules.rb")

class FileEmptyModulePortsAsModulesTest < ActiveSupport::TestCase
  def run_migration
    ActiveRecord::Migration.suppress_messages { FileEmptyModulePortsAsModules.new.up }
  end

  # Filed by the rule before it knew modules: written straight to the columns.
  def port(sc_name, types:, flags:, model: create(:model))
    hardpoint = create(:hardpoint, parent: model, source: :game_files, sc_name:, types:, flags:)
    hardpoint.update_columns(category: Hardpoint.categories[:unknown])
    hardpoint.builds.update_all(category: Hardpoint.categories[:unknown])
    hardpoint
  end

  test "an empty editable module port and its builds become a module slot" do
    model = create(:model)
    model.update_columns(updated_at: 1.day.ago)
    bay = port("hardpoint_module", types: %w[Module], flags: %w[editable], model:)

    run_migration

    assert_equal "module", bay.reload.category
    assert_equal ["module"], bay.builds.pluck(:category)
    assert_operator model.reload.updated_at, :>, 1.minute.ago
  end

  test "a locked module port and a port with a part stay as they are" do
    locked = port("hardpoint_module", types: %w[Misc Module], flags: %w[uneditable])
    misc = port("hardpoint_misc", types: %w[Misc], flags: %w[editable])

    run_migration

    assert_equal "unknown", locked.reload.category
    assert_equal "unknown", misc.reload.category
  end

  # Live's row holds a locked port; only the PTU build ships it empty.
  test "a ship whose port is a module slot in one build alone is refreshed" do
    model = create(:model)
    bay = create(:hardpoint, :without_build, parent: model, source: :game_files, sc_name: "hardpoint_module",
      types: %w[Misc], flags: %w[uneditable])
    bay.builds.create!(environment: "ptu", version: "1.1.0", **HardpointBuild.facts_from(bay),
      types: %w[Module], flags: %w[editable], category: :unknown)
    model.update_columns(updated_at: 1.day.ago)

    run_migration

    assert_equal ["module"], bay.builds.pluck(:category)
    assert_equal "unknown", bay.reload.category
    assert_operator model.reload.updated_at, :>, 1.minute.ago
  end
end
