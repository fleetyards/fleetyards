# frozen_string_literal: true

require "test_helper"
require "support/hangar_import_fixtures"

class HangarImportHangarExtensionTest < ActiveSupport::TestCase
  include HangarImportFixtures

  EXAMPLE_FILE = Rails.root.join("public/examples/hangar-extension-example.json")

  setup do
    load_loader_fixtures
    @user = create(:user)
  end

  # The file the import modal offers as a download. A sample that stops
  # importing is worse than none, so it is imported here rather than trusted.
  test "the published example file imports cleanly" do
    result = ::HangarImporter.new(import_of_example).run

    assert_empty result[:missing]
    assert_includes result[:imported], "Carrack"
    assert_predicate Vehicle.where(user_id: @user.id).purchased, :any?
  end

  # The Carrack creates its Ursa and C8X Pisces itself, as a loaner or a
  # bundled snub craft. Importing the extension's entries for them as well
  # would put each one in the hangar twice.
  test "skips a craft the parent ship already creates" do
    ursa = Model.find_by!(name: "Ursa")
    pisces = Model.find_by!(name: "C8X Pisces Expedition")
    carrack = Model.find_by!(name: "Carrack")
    ModelLoaner.create!(model: carrack, loaner_model: ursa)
    ModelLoaner.create!(model: carrack, loaner_model: pisces)

    result = ::HangarImporter.new(import_of_example).run

    assert_equal ["Avenger Titan", "Carrack", "F7C-M Super Hornet Heartseeker Mk I"], result[:imported]
    assert_empty Vehicle.where(user_id: @user.id, model: [ursa, pisces], loaner: false, bundled: false)
  end

  test "a Carrack sold with the C8X bundles the C8X in place of the C8" do
    carrack = Model.find_by!(name: "Carrack")
    c8x = Model.find_by!(name: "C8X Pisces Expedition")
    ModelSnubCraft.create!(model: carrack, snub_craft: Model.find_by!(name: "C8 Pisces"))

    result = ::HangarImporter.new(import_of_example).run

    vehicle = Vehicle.find_by!(user_id: @user.id, model: carrack, bundled: false)
    assert_equal [c8x.id], Vehicle.where(bundled: true, vehicle_id: vehicle.id).pluck(:model_id)
    assert_not_includes result[:imported], "C8X Pisces Expedition"
  end

  test "imports an included craft its parent does not create" do
    result = ::HangarImporter.new(import_of_example).run

    assert_equal ["Avenger Titan", "C8X Pisces Expedition", "Carrack", "F7C-M Super Hornet Heartseeker Mk I", "Ursa"],
      result[:imported]
  end

  test "imports an included craft whose parent matched nothing" do
    import = import_for([
      {matrix: "Ursa", name: "Ursa", included_with: "Bengal Carrier"},
      {matrix: "Bengal Carrier", name: "Bengal"}
    ])

    result = ::HangarImporter.new(import).run

    assert_equal ["Ursa"], result[:imported]
    assert_equal ["Bengal Carrier"], result[:missing]
  end

  test "skips the craft of every parent, one per parent" do
    give_the_carrack_an_ursa
    import = import_for([
      {matrix: "Carrack", name: "Carrack"},
      {matrix: "Carrack", name: "Carrack"},
      {matrix: "Ursa", name: "Ursa", included_with: "Carrack"},
      {matrix: "Ursa", name: "Ursa", included_with: "Carrack"}
    ])

    result = ::HangarImporter.new(import).run

    assert_equal ["Carrack", "Carrack"], result[:imported]
  end

  # Each Ursa the Carrack created stands in for one included entry, not for
  # every entry that names the same craft.
  test "imports the included craft beyond what the parent created" do
    give_the_carrack_an_ursa
    import = import_for([
      {matrix: "Carrack", name: "Carrack"},
      {matrix: "Ursa", name: "Ursa", included_with: "Carrack"},
      {matrix: "Ursa", name: "Ursa", included_with: "Carrack"}
    ])

    result = ::HangarImporter.new(import).run

    assert_equal ["Carrack", "Ursa"], result[:imported]
  end

  # A rejected parent creates no loaners, so nothing stands in for the craft.
  test "imports the craft of a parent the hangar rejected" do
    give_the_carrack_an_ursa
    Vehicle.create!(user_id: @user.id, model: Model.find_by!(name: "Avenger Titan"), serial: "L8-4261-HA")
    import = import_for([
      {matrix: "Carrack", name: "Carrack", ship_serial: "L8-4261-HA"},
      {matrix: "Ursa", name: "Ursa", included_with: "Carrack"}
    ])

    ::HangarImporter.new(import).run

    assert Vehicle.exists?(user_id: @user.id, model: Model.find_by!(name: "Ursa"), loaner: false, bundled: false)
  end

  test "imports a matrix name that names a paint as its hull, painted" do
    paint = ModelPaint.find_by!(name: "Caterpillar Pirate Edition")
    import = import_for([{matrix: "Caterpillar Pirate Edition", name: "Caterpillar Pirate Edition"}])

    ::HangarImporter.new(import).run

    vehicle = Vehicle.find_by!(user_id: @user.id)
    assert_equal paint.model_id, vehicle.model_id
    assert_equal [paint.id], vehicle.model_paint_ids
  end

  test "prefers the matrix name over the export alias" do
    import = import_for([{matrix: "F7C-M Super Hornet Heartseeker Mk I", name: "F7C-M Super Hornet Heartseeker"}])

    result = ::HangarImporter.new(import).run

    assert_equal ["F7C-M Super Hornet Heartseeker Mk I"], result[:imported]
  end

  test "falls back to the export alias when the matrix name matches nothing" do
    import = import_for([{matrix: "Avenger Titan Prototype", name: "Avenger Titan"}])

    result = ::HangarImporter.new(import).run

    assert_equal ["Avenger Titan"], result[:imported]
  end

  test "reports a miss under its matrix name" do
    import = import_for([{matrix: "Bengal Carrier", name: "Bengal"}])

    result = ::HangarImporter.new(import).run

    assert_equal ["Bengal Carrier"], result[:missing]
  end

  def give_the_carrack_an_ursa
    ModelLoaner.create!(model: Model.find_by!(name: "Carrack"), loaner_model: Model.find_by!(name: "Ursa"))
  end

  def import_of_example
    ::Imports::HangarImport.create!(user_id: @user.id, import: Rack::Test::UploadedFile.new(EXAMPLE_FILE))
  end

  def import_for(items)
    import = import_of_example
    import.update!(import_data: items)
    import
  end
end
