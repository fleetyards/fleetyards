# frozen_string_literal: true

require "test_helper"

class ModuleHardpointTest < ActiveSupport::TestCase
  # A module's cached fragments are keyed on the module, and it embeds the ships
  # it is linked to -- so unlinking one has to move the module too.
  test "unlinking a ship moves the module's updated_at" do
    link = create(:module_hardpoint)
    model_module = link.model_module
    model_module.update_columns(updated_at: 1.day.ago)

    link.destroy!

    assert_operator model_module.reload.updated_at, :>, 1.minute.ago
  end

  test "fill_missing_slots places a module linked before its hull had a slot" do
    model = create(:model)
    unplaced = create(:module_hardpoint, model:, slot: nil)
    placed = create(:module_hardpoint, model:, slot: "hardpoint_kept")
    stock = create(:component, sc_key: "rsi_module_base", category: "module", component_type: "Module")
    create(:hardpoint, parent: model, source: :game_files, sc_name: "hardpoint_module", category: :module, component: stock)

    ModuleHardpoint.fill_missing_slots(model)

    assert_equal "hardpoint_module", unplaced.reload.slot
    assert_equal "hardpoint_kept", placed.reload.slot
  end

  test "fill_missing_slots leaves a module unplaced while the hull has no slot for it" do
    model = create(:model)
    unplaced = create(:module_hardpoint, model:, slot: nil)

    ModuleHardpoint.fill_missing_slots(model)

    assert_nil unplaced.reload.slot
  end

  # A port live leaves empty that the next patch turns into a module slot: the
  # slot's own row still holds live's answer.
  test "stock_modules reads the slot and its stock module from the build shown" do
    Rails.configuration.stubs(:sc_data).returns({sources: {live: "1.0.0", ptu: "1.1.0"}, default: "live"})
    model = create(:model)
    stock = create(:component, sc_key: "ARGO_MPUV_Module_1T_CargoGrid", category: "module", component_type: "Module")
    fitted = create(:module_hardpoint, model:, slot: "hardpoint_module",
      model_module: create(:model_module, sc_key: "ARGO_MPUV_Module_1T_CargoGrid"))
    port = create(:hardpoint, :without_build, parent: model, source: :game_files, sc_name: "hardpoint_module", category: :unknown)
    port.builds.create!(environment: "live", version: "1.0.0", **HardpointBuild.facts_from(port))
    port.builds.create!(environment: "ptu", version: "1.1.0", **HardpointBuild.facts_from(port), category: :module, component: stock)

    ScData::Source.with(ScData::Source.find("live")) do
      assert_empty ModuleHardpoint.stock_modules(model)
    end
    ScData::Source.with(ScData::Source.find("ptu")) do
      assert_equal({"hardpoint_module" => fitted.model_module_id}, ModuleHardpoint.stock_modules(model))
    end
  end

  test "stock_modules leaves a slot empty where the build fits nothing" do
    Rails.configuration.stubs(:sc_data).returns({sources: {live: "1.0.0", ptu: "1.1.0"}, default: "live"})
    model = create(:model)
    stock = create(:component, sc_key: "ARGO_MPUV_Module_1T_CargoGrid", category: "module", component_type: "Module")
    create(:module_hardpoint, model:, slot: "hardpoint_module",
      model_module: create(:model_module, sc_key: "ARGO_MPUV_Module_1T_CargoGrid"))
    port = create(:hardpoint, :without_build, parent: model, source: :game_files, sc_name: "hardpoint_module", category: :module, component: stock)
    port.builds.create!(environment: "live", version: "1.0.0", **HardpointBuild.facts_from(port))
    port.builds.create!(environment: "ptu", version: "1.1.0", **HardpointBuild.facts_from(port), component: nil)

    ScData::Source.with(ScData::Source.find("ptu")) do
      assert_empty ModuleHardpoint.stock_modules(model)
    end
  end

  # The config names a build as soon as it is pushed; until its load has run the
  # rows are the previous build's, and that is the one shown.
  test "stock_modules reads the build served while the configured one is not loaded" do
    Rails.configuration.stubs(:sc_data).returns({sources: {live: "1.0.0", ptu: "1.2.0"}, default: "live"})
    model = create(:model)
    stock = create(:component, sc_key: "ARGO_MPUV_Module_1T_CargoGrid", category: "module", component_type: "Module")
    fitted = create(:module_hardpoint, model:, slot: "hardpoint_module",
      model_module: create(:model_module, sc_key: "ARGO_MPUV_Module_1T_CargoGrid"))
    port = create(:hardpoint, :without_build, parent: model, source: :game_files, sc_name: "hardpoint_module", category: :unknown)
    port.builds.create!(environment: "live", version: "1.0.0", **HardpointBuild.facts_from(port))
    port.builds.create!(environment: "ptu", version: "1.1.0", **HardpointBuild.facts_from(port), category: :module, component: stock)

    ScData::Source.with(ScData::Source.find("ptu")) do
      assert_equal({"hardpoint_module" => fitted.model_module_id}, ModuleHardpoint.stock_modules(model))
    end
  end

  # A load runs before its build is served: the slots it places a module in are
  # the ones it has just written.
  test "fill_missing_slots places a module in a slot only the build being loaded has" do
    Rails.configuration.stubs(:sc_data).returns({sources: {live: "1.0.0", ptu: "1.1.0"}, default: "live"})
    model = create(:model)
    unplaced = create(:module_hardpoint, model:, slot: nil,
      model_module: create(:model_module, sc_key: "ARGO_MPUV_Module_1T_CargoGrid"))
    stock = create(:component, sc_key: "ARGO_MPUV_Module_1T_CargoGrid", category: "module", component_type: "Module")
    port = create(:hardpoint, :without_build, parent: model, source: :game_files, sc_name: "hardpoint_module", category: :unknown)
    port.builds.create!(environment: "live", version: "1.0.0", **HardpointBuild.facts_from(port))
    port.builds.create!(environment: "ptu", version: "1.0.0", **HardpointBuild.facts_from(port))
    port.builds.create!(environment: "ptu", version: "1.1.0", **HardpointBuild.facts_from(port), category: :module, component: stock)
    Imports::ScData::AllImport.create!(version: "1.0.0", aasm_state: "finished")
    loading = ScData::Source.find("ptu")

    ScData::Source.with(loading) { ModuleHardpoint.fill_missing_slots(model, source: loading) }

    assert_equal "hardpoint_module", unplaced.reload.slot
  end

  # The RSI import runs under the default source, but a module's slot is shared
  # by every source.
  test "derive_slot finds a slot only another environment's build has" do
    Rails.configuration.stubs(:sc_data).returns({sources: {live: "1.0.0", ptu: "1.1.0"}, default: "live"})
    model = create(:model)
    model_module = create(:model_module, sc_key: "ARGO_MPUV_Module_1T_CargoGrid")
    stock = create(:component, sc_key: "ARGO_MPUV_Module_1T_CargoGrid", category: "module", component_type: "Module")
    port = create(:hardpoint, :without_build, parent: model, source: :game_files, sc_name: "hardpoint_module", category: :unknown)
    port.builds.create!(environment: "live", version: "1.0.0", **HardpointBuild.facts_from(port))
    port.builds.create!(environment: "ptu", version: "1.1.0", **HardpointBuild.facts_from(port), category: :module, component: stock)

    assert_equal "hardpoint_module", ModuleHardpoint.derive_slot(model, model_module)
  end

  test "derive_slot prefers the build being loaded over another environment's" do
    Rails.configuration.stubs(:sc_data).returns({sources: {live: "1.0.0", ptu: "1.1.0"}, default: "live"})
    model = create(:model)
    model_module = create(:model_module, name: "Front Cargo", sc_key: "RETA_Cargo_Front")
    base = create(:component, sc_key: "RETA_Base", category: "module", component_type: "Module")
    front = create(:hardpoint, :without_build, parent: model, source: :game_files, sc_name: "hardpoint_module_front", component: base)
    front.builds.create!(environment: "live", version: "1.0.0", **HardpointBuild.facts_from(front))
    renamed = create(:hardpoint, :without_build, parent: model, source: :game_files, sc_name: "hardpoint_module_bow", component: base)
    renamed.builds.create!(environment: "ptu", version: "1.1.0", **HardpointBuild.facts_from(renamed),
      component: create(:component, sc_key: "RETA_Cargo_Front", category: "module", component_type: "Module"))
    loading = ScData::Source.find("ptu")

    assert_equal "hardpoint_module_front", ModuleHardpoint.derive_slot(model, model_module, sources: [ScData::Source.find("live")])
    assert_equal "hardpoint_module_bow", ModuleHardpoint.derive_slot(model, model_module, sources: [loading, ScData::Source.find("live")])
  end

  test "game_file_slots loads only the ports a build or the row calls a module slot" do
    model = create(:model)
    create_list(:hardpoint, 3, parent: model, source: :game_files, component: create(:component, category: "weapons"))
    create(:hardpoint, parent: model, source: :game_files, sc_name: "hardpoint_module",
      component: create(:component, category: "module", component_type: "Module"))
    loaded = 0
    counter = ->(*, payload) { loaded += payload[:record_count] if payload[:class_name] == "Hardpoint" }

    slots = ActiveSupport::Notifications.subscribed(counter, "instantiation.active_record") do
      ModuleHardpoint.game_file_slots(model)
    end

    assert_equal ["hardpoint_module"], slots.map(&:sc_name)
    assert_equal 1, loaded
  end
end
