# frozen_string_literal: true

require "test_helper"
require "support/hangar_import_fixtures"

class HangarImporterTest < ActiveSupport::TestCase
  include HangarImportFixtures

  setup do
    load_loader_fixtures
    @user = create(:user)
    @import_file = Rack::Test::UploadedFile.new(Rails.root.join("test/fixtures/imports/export.json"))
    @import = ::Imports::HangarImport.create!(user_id: @user.id, import: @import_file)
    @model = Model.order(:name).first
  end

  test "an exported ship keeps the snub craft it came with in place of its model's" do
    carrack = Model.find_by!(name: "Carrack")
    c8x = Model.find_by!(name: "C8X Pisces Expedition")
    ModelSnubCraft.create!(model: carrack, snub_craft: Model.find_by!(name: "C8 Pisces"))

    ::HangarImporter.new(import_for([
      {name: "Carrack", slug: carrack.slug, snub_craft_swaps: [{"replaces" => "C8 Pisces", "with" => "C8X Pisces Expedition"}]}
    ])).run

    vehicle = Vehicle.find_by!(user_id: @user.id, model: carrack, bundled: false)
    assert_equal [c8x.id], Vehicle.where(bundled: true, vehicle_id: vehicle.id).pluck(:model_id)
  end

  test "imports all data" do
    result = ::HangarImporter.new(@import).run
    assert_equal({missing: [], imported: HangarImportFixtures::IMPORTED_SHIPS, success: true}, result)
  end

  # An import runs inline in the request, so the user is the `whodunnit` -- no
  # actor-based guard excludes it. It builds the hangar rather than editing it.
  # The job loads the import by id rather than carrying the instance the request
  # built, so every assertion that runs against `@import` proves nothing about
  # what the job actually sees. `import_data` was written by an `after_create`
  # callback and therefore never reached the column at all.
  test "runs against a record loaded fresh, the way the job does" do
    result = ::HangarImporter.new(::Imports::HangarImport.find(@import.id)).run

    assert_equal HangarImportFixtures::IMPORTED_SHIPS, result[:imported]
    assert_predicate Vehicle.where(user_id: @user.id), :any?
  end

  test "stores the parsed file on the record" do
    import = ::Imports::HangarImport.create!(
      user_id: @user.id,
      import: Rack::Test::UploadedFile.new(Rails.root.join("test/fixtures/imports/export.json"))
    )

    refute_nil import.reload.import_data
  end

  test "keeps the ships beside an entry that is not an object" do
    file = Tempfile.new(["import", ".json"])
    file.write([@model.name, {name: @model.name}].to_json)
    file.rewind
    import = ::Imports::HangarImport.create!(
      user_id: @user.id,
      import: Rack::Test::UploadedFile.new(file.path, "application/json")
    )

    assert_equal [{name: @model.name}], import.reload.import_data
  ensure
    file&.close!
  end

  test "records no versions" do
    assert_no_difference -> { PaperTrail::Version.where(item_type: "Vehicle").count } do
      ::HangarImporter.new(@import).run
    end

    assert_predicate Vehicle.where(user_id: @user.id), :any?
  end

  # Neither of these was asserted, which is how `wanted: item[:wanted] ||
  # !item[:purchased] || true` survived: every import landed on the wishlist,
  # and `Vehicle#reset_hangar_groups` then destroyed any group assignment the
  # importer had just made.
  test "imports owned ships as owned, not onto the wishlist" do
    ::HangarImporter.new(@import).run

    assert_predicate Vehicle.where(user_id: @user.id).purchased, :any?
    assert_empty Vehicle.where(user_id: @user.id).wanted
  end

  test "keeps an explicit wishlist entry on the wishlist" do
    file = Rack::Test::UploadedFile.new(Rails.root.join("test/fixtures/imports/export.json"))
    import = ::Imports::HangarImport.create!(user_id: @user.id, import: file)
    import.update!(import_data: [{name: @model.name, slug: @model.slug, wanted: true}])

    ::HangarImporter.new(import).run

    assert_predicate Vehicle.find_by(user_id: @user.id), :wanted?
  end

  test "keeps how a ship was acquired" do
    import = import_for([{name: @model.name, slug: @model.slug, bought_via: "reward_or_loot"}])

    ::HangarImporter.new(import).run

    assert_predicate Vehicle.find_by(user_id: @user.id), :bought_via_reward_or_loot?
  end

  test "keeps the visibility a file gives a ship" do
    import = import_for([{name: @model.name, slug: @model.slug, public: false}])

    ::HangarImporter.new(import).run

    assert_not_predicate Vehicle.find_by(user_id: @user.id, loaner: false, bundled: false), :public?
  end

  test "gives a ship the file says nothing about the owner's visibility for new ships" do
    @user.update!(new_vehicles_public: true)
    import = import_for([{name: @model.name, slug: @model.slug}])

    ::HangarImporter.new(import).run

    assert_predicate Vehicle.find_by(user_id: @user.id, loaner: false, bundled: false), :public?

    Vehicle.where(user_id: @user.id).destroy_all
    @user.update!(new_vehicles_public: false)

    ::HangarImporter.new(import_for([{name: @model.name, slug: @model.slug}])).run

    assert_not_predicate Vehicle.find_by(user_id: @user.id, loaner: false, bundled: false), :public?
  end

  test "assigns the groups named in the file when no target group is set" do
    create_group("Main")
    import = import_for([{name: @model.name, slug: @model.slug, groups: ["Main"]}])

    ::HangarImporter.new(import).run

    assert_equal ["Main"], vehicle_group_names
  end

  test "a target group overrides the groups named in the file" do
    create_group("Main")
    import = import_for([{name: @model.name, slug: @model.slug, groups: ["Main"]}], group: create_group("RSI"))

    ::HangarImporter.new(import).run

    assert_equal ["RSI"], vehicle_group_names
  end

  test "a target group reaches an item that names no group of its own" do
    import = import_for([{name: @model.name, slug: @model.slug}], group: create_group("RSI"))

    ::HangarImporter.new(import).run

    assert_equal ["RSI"], vehicle_group_names
  end

  test "does not start an import that was cancelled while queued" do
    import = import_for([{name: @model.name, slug: @model.slug}])
    import.request_cancel!

    assert_nil ::HangarImporter.new(import).run

    assert_empty Vehicle.where(user_id: @user.id)
    assert_predicate import.reload, :cancelled?
  end

  test "keeps what it already created when cancelled mid-run" do
    interval = ::HangarImporter::CANCEL_CHECK_INTERVAL
    import = import_for(Array.new(interval * 3) { {name: @model.name, slug: @model.slug} })

    importer = ::HangarImporter.new(import)
    checks = 0
    importer.define_singleton_method(:stop_requested?) do |index|
      next false unless (index % interval).zero?

      checks += 1
      import.request_cancel! if checks == 2
      import.reload.cancel_requested_at.present?
    end

    result = importer.run

    assert_equal interval, Vehicle.where(user_id: @user.id).count
    assert_predicate import.reload, :cancelled?
    refute result[:success]
  end

  # A hangar export can carry an entry with a slug and no name at all. Both the
  # name mapping and the query used to assume a name was there.
  test "imports an item that carries only a slug" do
    import = import_for([{slug: @model.slug}])

    result = ::HangarImporter.new(import).run

    assert_equal [@model.name], result[:imported]
  end

  test "imports the paints an export lists as owned" do
    owned = create(:model_paint, model: @model)
    other_model_paint = create(:model_paint)
    import = import_for([{slug: @model.slug, paint_slugs: [owned.slug, other_model_paint.slug]}])

    ::HangarImporter.new(import).run

    assert_equal [owned.id], Vehicle.find_by!(user_id: @user.id).model_paint_ids
  end

  test "imports the single paint an older export names as owned" do
    paint = create(:model_paint, model: @model)
    import = import_for([{paint_slug: paint.slug}])

    ::HangarImporter.new(import).run

    vehicle = Vehicle.find_by!(user_id: @user.id)
    assert_equal @model.id, vehicle.model_id
    assert_equal [paint.id], vehicle.model_paint_ids
  end

  test "imports a Starship42 Best in Show ship with its paint" do
    paint = ModelPaint.find_by!(rsi_name: "Caterpillar Best In Show Edition 2949")
    import = import_for([{name: "caterpillar 2949 best in show"}])

    ::HangarImporter.new(import).run

    vehicle = Vehicle.find_by!(user_id: @user.id)
    assert_equal paint.model_id, vehicle.model_id
    assert_equal [paint.id], vehicle.model_paint_ids
  end

  # Import data is stored with symbol keys, so a lookup by a string key
  # silently found nothing and the bomber came in without its torpedo bays.
  test "gives a Retaliator Bomber its torpedo bays" do
    front = create(:model_module, name: "Front Torpedo Bay")
    rear = create(:model_module, name: "Rear Torpedo Bay")
    import = import_for([{name: "Retaliator Bomber"}])

    ::HangarImporter.new(import).run

    assert_equal [front.id, rear.id].sort, Vehicle.find_by!(user_id: @user.id).model_module_ids.sort
  end

  test "imports a ship whose serial predates the game format, without it" do
    import = import_for([{slug: @model.slug, ship_serial: "SUB FLAGSHIP"}])

    ::HangarImporter.new(import).run

    vehicle = Vehicle.find_by!(user_id: @user.id)
    assert_nil vehicle.serial
  end

  test "imports a serial in the game format" do
    import = import_for([{slug: @model.slug, ship_serial: "l84261ha"}])

    ::HangarImporter.new(import).run

    assert_equal "L8-4261-HA", Vehicle.find_by!(user_id: @user.id).serial
  end

  test "reports an unmatched slug-only item under its slug" do
    import = import_for([{slug: "no-such-ship"}])

    result = ::HangarImporter.new(import).run

    assert_equal ["no-such-ship"], result[:missing]
    refute result[:success]
  end

  # `paint_slug` becomes the slug the lookup uses, so a paint-only item clears
  # the identifies-nothing guard -- and had nothing left to be reported under.
  # `sort` raises on one nil beside a string, which is a named miss away.
  test "reports an unmatched paint-only item beside a named one" do
    import = import_for([{paint_slug: "no-such-paint"}, {name: "No Such Ship"}])

    result = ::HangarImporter.new(import).run

    assert_equal ["No Such Ship", "no-such-paint"], result[:missing]
  end

  test "skips an item that identifies nothing" do
    import = import_for([{groups: ["Main"]}, {name: @model.name}])

    result = ::HangarImporter.new(import).run

    assert_equal [@model.name], result[:imported]
    assert_empty result[:missing]
  end

  test "does not report success when nothing matched" do
    import = import_for([{name: "No Such Ship"}])

    result = ::HangarImporter.new(import).run

    refute result[:success]
    assert_equal ["No Such Ship"], result[:missing]
  end

  # `cancelled` is only ever set at a checkpoint, so a cancellation that lands
  # after the last one left `output` claiming success while the record itself
  # went to `cancelled`.
  test "does not report success when the cancellation lands after the last checkpoint" do
    import = import_for([{name: @model.name, slug: @model.slug}])

    importer = ::HangarImporter.new(import)
    importer.define_singleton_method(:stop_requested?) do |_index|
      import.request_cancel!
      false
    end

    result = importer.run

    refute result[:success]
    assert_predicate import.reload, :cancelled?
    assert_equal [@model.name], result[:imported]
  end

  def create_group(name)
    HangarGroup.create!(user_id: @user.id, name:, color: "#ffffff")
  end

  def vehicle_group_names
    Vehicle.find_by(user_id: @user.id).hangar_groups.pluck(:name)
  end

  def import_for(items, group: nil)
    file = Rack::Test::UploadedFile.new(Rails.root.join("test/fixtures/imports/export.json"))
    import = ::Imports::HangarImport.create!(user_id: @user.id, import: file, hangar_group_id: group&.id)
    import.update!(import_data: items)
    import
  end
end
