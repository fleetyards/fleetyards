# frozen_string_literal: true

require "test_helper"
require "support/modular_hull_helper"

class ModularHullRetiredTest < ActiveSupport::TestCase
  include ModularHullHelper

  setup do
    @user = create(:user)
    @mpuv = create(:model, name: "MPUV", rsi_name: "MPUV", rsi_id: 268)
    @cargo = create(:model, name: "MPUV Cargo", rsi_name: "MPUV Cargo", rsi_id: 114, hidden: true)
    @personnel = create(:model, name: "MPUV Personnel", rsi_name: "MPUV Personnel", rsi_id: 113)
    @modules = create_mpuv_modules(@mpuv)
  end

  private def buyback(**attributes)
    create(:buyback_pledge, user: @user, name: "Standalone Ship - MPUV", **attributes)
  end

  test "a ship stands for the hull once it is hidden and the hull is live" do
    assert_equal @mpuv, ModularHull.successor(@cargo)
    assert_nil ModularHull.successor(@personnel)
    assert_nil ModularHull.successor(@mpuv)
    assert_nil ModularHull.successor(nil)

    ModelModuleBuild.where(model_module: @modules["1T"]).delete_all

    assert_nil ModularHull.successor(@cargo)
  end

  test "a buy-back naming a hidden ship returns the hull" do
    assert_equal({"mpuv cargo" => @mpuv, "mpuv personnel" => @personnel},
      Rsi::UpgradeTitles.models_by_name(["mpuv cargo", "mpuv personnel"]))

    listed = buyback(kind: "ship", contained: "MPUV Cargo and 2 items")
    packed = buyback(kind: "package", contained: "2 ships and 2 items", ship_names: ["MPUV Cargo", "Pulse"])
    buyback(kind: "ship", contained: "MPUV Personnel and 2 items")

    assert_equal [listed, packed].to_set, BuybackPledge.obtaining_model(@mpuv.slug).to_set
  end

  test "a buy-back upgrade to a hidden ship is stored as one to the hull" do
    BuybackPledges::Sync.new(@user, [
      {id: "1", kind: "upgrade", name: "Upgrade - MPUV Cargo to MPUV Personnel", upgrade_from_ship_id: 114, upgrade_to_ship_id: 113}
    ]).run

    pledge = @user.buyback_pledges.sole
    assert_equal [@mpuv, @personnel], [pledge.upgrade_from_model, pledge.upgrade_to_model]
  end

  test "an owned upgrade naming a hidden ship is found by the hull" do
    upgrade = create(:hangar_pledge_item, user: @user, kind: "ccu", name: "Upgrade - MPUV Cargo to Cutlass Black")

    assert_equal [upgrade], HangarPledgeItem.upgrade_for_model(@mpuv.slug, 1).to_a
  end

  test "a hidden ship lent as a loaner is lent as the hull" do
    idris = create(:model, name: "Idris-M")
    html = "<table><tbody><tr><td>Idris-M</td><td>MPUV Cargo, MPUV Passenger</td></tr></tbody></table>"

    Rsi::LoanerLoader.new.run(html)

    assert_equal [[@mpuv, @modules["1C"]], [@personnel, nil]].to_set,
      ModelLoaner.where(model: idris).map { |loaner| [loaner.loaner_model, loaner.model_module] }.to_set

    parent = create(:vehicle, user: @user, model: idris.reload)

    assert_equal [[@mpuv, [@modules["1C"]]], [@personnel, []]].to_set,
      Vehicle.where(vehicle_id: parent.id, loaner: true).map { |vehicle| [vehicle.model, vehicle.model_modules.to_a] }.to_set
  end

  test "a link pointed at another ship drops the module of the one before" do
    craft = ModelSnubCraft.create!(model: create(:model), snub_craft: @mpuv, model_module: @modules["1P"])
    loaner = ModelLoaner.create!(model: create(:model), loaner_model: @mpuv, model_module: @modules["1P"])

    craft.update!(snub_craft: @personnel)
    loaner.update!(loaner_model: @personnel)

    assert_equal [nil, nil], [craft.reload.model_module, loaner.reload.model_module]
  end

  test "an import of a hidden ship adds the hull with its module" do
    import = ::Imports::HangarImport.create!(user_id: @user.id,
      import: Rack::Test::UploadedFile.new(Rails.root.join("test/fixtures/imports/export.json")))
    import.update!(import_data: [{name: "MPUV Cargo", slug: @cargo.slug}, {name: "MPUV Personnel", slug: @personnel.slug}])

    ::HangarImporter.new(import).run

    assert_equal [[@mpuv, [@modules["1C"]]], [@personnel, []]].to_set,
      @user.vehicles.map { |vehicle| [vehicle.model, vehicle.model_modules.to_a] }.to_set
  end
end
