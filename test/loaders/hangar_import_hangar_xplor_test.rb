# frozen_string_literal: true

require "test_helper"
require "support/hangar_import_fixtures"

class HangarImportHangarXplorTest < ActiveSupport::TestCase
  include HangarImportFixtures

  setup do
    load_loader_fixtures
    @user = create(:user)
    @import_file = Rack::Test::UploadedFile.new(Rails.root.join("test/fixtures/imports/hangarXPLOR.json"))
    @import = ::Imports::HangarImport.create!(user_id: @user.id, import: @import_file)
  end

  test "imports all data from hangarXPLOR export" do
    result = ::HangarImporter.new(@import).run
    assert_equal({missing: [], imported: HangarImportFixtures::IMPORTED_SHIPS_HANGAR_XPLOR, success: true}, result)
  end

  # Hangar XPLORer fills `ship_name` from its own ship list unless the owner
  # gave the ship a name, so an unnamed ship arrives carrying its standard
  # name in the field that holds a custom one.
  test "does not take the standard name of an unnamed ship for a custom name" do
    import = import_for([xplor_row(name: "Aurora ES", ship_code: "RSI_Aurora_Mk_I_ES", ship_name: "Aurora Mk I ES")])

    ::HangarImporter.new(import).run

    assert_nil Vehicle.find_by!(user_id: @user.id).name
  end

  test "keeps the name the owner gave the ship" do
    import = import_for([xplor_row(name: "Aurora ES", ship_code: "RSI_Aurora_Mk_I_ES", ship_name: "Bob's Bus")])

    ::HangarImporter.new(import).run

    assert_equal "Bob's Bus", Vehicle.find_by!(user_id: @user.id).name
  end

  # A ship newer than the vendored list still carries its standard name.
  test "does not take a model's own name for a custom name" do
    import = import_for([xplor_row(name: "Avenger Titan", ship_code: "AEGS_Avenger_Titan_Mk_II", ship_name: "Avenger Titan")])

    ::HangarImporter.new(import).run

    assert_nil Vehicle.find_by!(user_id: @user.id).name
  end

  test "does not take a standard name for a custom name on a painted ship" do
    paint = ModelPaint.find_by!(name: "Caterpillar Pirate Edition")
    import = import_for([xplor_row(name: "Caterpillar Pirate Edition", ship_code: "DRAK_Caterpillar_Pirate", ship_name: "Caterpillar Pirate Edition")])

    ::HangarImporter.new(import).run

    vehicle = Vehicle.find_by!(user_id: @user.id)
    assert_equal paint.model_id, vehicle.model_id
    assert_nil vehicle.name
  end

  test "imports a painted ship RSI renamed along with its hull" do
    paint = ModelPaint.find_by!(slug: "constellation-phoenix-emerald")
    import = import_for([xplor_row(name: "Constellation Mk IV Phoenix Emerald", ship_code: "RSI_Constellation_Phoenix_Emerald")])

    result = ::HangarImporter.new(import).run

    assert_empty result[:missing]
    assert_equal paint.model_id, Vehicle.find_by!(user_id: @user.id).model_id
  end

  # The edition paints carry only their hangar name, which another ship's paint
  # can share, so the import finds them by their store name.
  %w[Carbon Talus].product(["Argo Mole - %s Edition", "MOLE - %s Edition"]).each do |edition, format|
    name = format % edition

    test "imports #{name} as the MOLE's own #{edition} paint" do
      paint = ModelPaint.find_by!(rsi_name: "Argo Mole #{edition} Edition")
      create(:model_paint, model: Model.where.not(id: paint.model_id).first!, name: edition)
      paint.update!(name: edition)
      import = import_for([xplor_row(name:, ship_code: "ARGO_MOLE_#{edition}")])

      result = ::HangarImporter.new(import).run

      assert_empty result[:missing]
      vehicle = Vehicle.find_by!(user_id: @user.id)
      assert_equal paint.model_id, vehicle.model_id
      assert_equal [paint.id], vehicle.model_paint_ids
    end
  end

  test "reads an RSI ship name spelt with an en dash" do
    paint = ModelPaint.find_by!(rsi_name: "Argo Mole Carbon Edition")
    import = import_for([xplor_row(name: "MOLE – Carbon Edition ", ship_code: "ARGO_MOLE_Carbon")])

    ::HangarImporter.new(import).run

    assert_equal [paint.id], Vehicle.find_by!(user_id: @user.id).model_paint_ids
  end

  test "falls back to a custom name beside a standard ship name" do
    import = import_for([xplor_row(name: "Aurora ES", ship_code: "RSI_Aurora_Mk_I_ES", ship_name: "Aurora Mk I ES", custom_name: "Bob's Bus")])

    ::HangarImporter.new(import).run

    assert_equal "Bob's Bus", Vehicle.find_by!(user_id: @user.id).name
  end

  # A Fleetyards export carries `ship_code` and `ship_name` too, but its
  # `ship_name` is always the name the owner chose.
  test "keeps a name from another format that matches a standard name" do
    import = import_for([{name: "Aurora ES", ship_code: "RSI_Aurora_Mk_I_ES", ship_name: "Aurora Mk I ES"}])

    ::HangarImporter.new(import).run

    assert_equal "Aurora Mk I ES", Vehicle.find_by!(user_id: @user.id).name
  end

  test "keeps a custom name even when it matches a standard name" do
    import = import_for([xplor_row(name: "Aurora ES", ship_code: "RSI_Aurora_Mk_I_ES", ship_name: "Aurora Mk I ES", custom_name: "Aurora ES")])

    ::HangarImporter.new(import).run

    assert_equal "Aurora ES", Vehicle.find_by!(user_id: @user.id).name
  end

  test "keeps a name exactly as the file spells it" do
    import = import_for([{name: "Aurora ES", ship_name: "The  Red  One"}])

    ::HangarImporter.new(import).run

    assert_equal "The  Red  One", Vehicle.find_by!(user_id: @user.id).name
  end

  test "imports a ship whose name the file gives as a number" do
    import = import_for([xplor_row(name: "Aurora ES", ship_code: "RSI_Aurora_Mk_I_ES", ship_name: 7)])

    ::HangarImporter.new(import).run

    assert_equal "7", Vehicle.find_by!(user_id: @user.id).name
  end

  # The file the import modal offers as a download. A sample that stops
  # importing is worse than none, so it is imported here rather than trusted.
  test "the published example file imports cleanly" do
    file = Rack::Test::UploadedFile.new(Rails.root.join("public/examples/hangar-xplor-example.json"))
    import = ::Imports::HangarImport.create!(user_id: @user.id, import: file)

    result = ::HangarImporter.new(import).run

    assert_empty result[:missing]
    assert_equal ["325a", "Avenger Titan", "Cutlass Black"], result[:imported]
    assert_predicate Vehicle.where(user_id: @user.id).purchased, :any?
  end

  def xplor_row(**attributes)
    {
      manufacturer_code: "RSI", manufacturer_name: "Roberts Space Industries",
      lti: true, warbond: false, entity_type: "ship",
      pledge_id: "00000001", pledge_name: "Package", pledge_date: "January 1, 2020", pledge_cost: "$45.00 USD"
    }.merge(attributes)
  end

  def import_for(items)
    import = ::Imports::HangarImport.create!(user_id: @user.id, import: @import_file)
    import.update!(import_data: items)
    import
  end
end
