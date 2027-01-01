# frozen_string_literal: true

require "test_helper"
require "webmock/minitest"

class PaintsImporterTest < ActiveSupport::TestCase
  IMAGE_URL = "https://robertsspaceindustries.com/media/paint.jpg"

  setup do
    stub_request(:get, IMAGE_URL)
      .to_return(status: 200, body: "image", headers: {"Content-Type" => "image/jpeg"})
  end

  def hangar_sync(*names)
    create(
      :import,
      :hangar_sync,
      input: names.map { |name| {"type" => "skin", "name" => name, "image" => IMAGE_URL} }
    )
  end

  test "#run imports a paint for every model the source name maps to" do
    aurora_cl = create(:model, name: "Aurora Mk I CL")
    aurora_es = create(:model, name: "Aurora Mk I ES")
    hangar_sync("Aurora Mk I - Dread Pirate Paint")

    PaintsImporter.new.run

    assert_equal ["Dread Pirate"], aurora_cl.paints.pluck(:name)
    assert_equal ["Dread Pirate"], aurora_es.paints.pluck(:name)
  end

  test "#run imports an MPUV paint for the renamed Tractor too" do
    ships = ["MPUV", "MPUV Cargo", "MPUV Personnel"].map { |name| create(:model, name:) }
    hangar_sync("MPUV - Firebrand Paint")

    PaintsImporter.new.run

    ships.each { |ship| assert_equal ["Firebrand"], ship.paints.pluck(:name) }
  end

  test "#run links a pledge synced before its paint was in the catalogue" do
    nomad = create(:model, name: "Nomad")
    item = create(:hangar_pledge_item, name: "Nomad IceBreak Livery")
    hangar_sync("Nomad IceBreak Livery")

    PaintsImporter.new.run

    assert_equal nomad.paints.pluck(:id), item.reload.model_paints.pluck(:id)
  end

  test "#run files both of RSI's names for a paint under one paint" do
    nomad = create(:model, name: "Nomad")
    hangar_sync("Nomad IceBreak Livery", "Nomad - IceBreak Paint")

    PaintsImporter.new.run

    assert_equal ["IceBreak"], nomad.paints.pluck(:name)
  end

  test "#run skips syncs without a list and items that are not skins with an image" do
    arrow = create(:model, name: "Arrow")
    create(:import, :hangar_sync, input: {"error" => "unreadable"})
    create(
      :import,
      :hangar_sync,
      input: [
        {"type" => "skin", "name" => "Arrow - Twilight Paint", "image" => ""},
        {"type" => "ship", "name" => "Arrow - Metallic Grey Paint", "image" => IMAGE_URL}
      ]
    )
    hangar_sync("Arrow - Twilight Paint", "Arrow - Twilight Paint")

    results = PaintsImporter.new.run

    assert_equal ["Twilight"], arrow.paints.pluck(:name)
    assert_equal 1, results[:new][:count]
  end

  test "#run skips skins RSI still lists under a [TEMP working title" do
    create(:model, name: "MTC")
    hangar_sync("[TEMP MTC CFP", "[TEMP] MTC Headhunters")

    results = PaintsImporter.new.run

    assert_empty results[:model_not_found][:items]
    refute PaintsImporter.actionable?(results)
  end

  test "#run for a single model imports a series paint into the whole series" do
    aurora_cl = create(:model, name: "Aurora Mk I CL")
    aurora_es = create(:model, name: "Aurora Mk I ES")
    hangar_sync("Aurora Mk I - Dread Pirate Paint")

    results = PaintsImporter.new(model: aurora_cl).run

    assert_equal ["Dread Pirate"], aurora_cl.paints.pluck(:name)
    assert_equal ["Dread Pirate"], aurora_es.paints.pluck(:name)
    assert_equal 2, results[:new][:count]
  end

  test "#run for a single model skips paints belonging to other models" do
    arrow = create(:model, name: "Arrow")
    nomad = create(:model, name: "Nomad")
    hangar_sync("Nomad - Ice Break Paint", "Arrow - Twilight Paint")

    results = PaintsImporter.new(model: arrow).run

    assert_equal ["Twilight"], arrow.paints.pluck(:name)
    assert_empty nomad.paints
    assert_equal 0, results[:model_not_found][:count]
  end

  test "#run for a single model reports a paint it already has as existing" do
    arrow = create(:model, name: "Arrow")
    create(:model_paint, model: arrow, name: "Twilight")
    hangar_sync("Arrow - Twilight Paint")

    results = PaintsImporter.new(model: arrow).run

    assert_equal 1, results[:existing][:count]
    assert_equal 0, results[:new][:count]
    assert_equal ["Twilight"], arrow.paints.pluck(:name)
  end

  test "#run gives an existing paint without a picture the store image" do
    arrow = create(:model, name: "Arrow")
    paint = create(:model_paint, model: arrow, name: "Twilight")
    hangar_sync("Arrow - Twilight Paint")

    PaintsImporter.new(model: arrow).run

    assert_equal "paint.jpg", paint.reload.store_image.filename.to_s
  end

  test "#run leaves the picture of an existing paint alone" do
    arrow = create(:model, name: "Arrow")
    paint = create(:model_paint, model: arrow, name: "Twilight")
    paint.store_image.attach(io: StringIO.new("curated"), filename: "curated.jpg", content_type: "image/jpeg")
    hangar_sync("Arrow - Twilight Paint")

    PaintsImporter.new(model: arrow).run

    assert_equal "curated.jpg", paint.reload.store_image.filename.to_s
  end

  test "#run imports a Sabre Raven paint into the Raven EX as well" do
    raven = create(:model, name: "Sabre Raven")
    raven_ex = create(:model, name: "Sabre Raven EX")
    sabre = create(:model, name: "Sabre")
    hangar_sync("Sabre Raven - Ironclad Paint")

    PaintsImporter.new.run

    assert_equal ["Ironclad"], raven.paints.pluck(:name)
    assert_equal ["Ironclad"], raven_ex.paints.pluck(:name)
    assert_empty sabre.paints
  end

  test "#run imports an Ironclad paint into the Ironclad Assault as well" do
    ironclad = create(:model, name: "Ironclad")
    assault = create(:model, name: "Ironclad Assault")
    hangar_sync("Ironclad - Aquamarine Paint")

    PaintsImporter.new.run

    assert_equal ["Aquamarine"], ironclad.paints.pluck(:name)
    assert_equal ["Aquamarine"], assault.paints.pluck(:name)
  end

  test "#run imports a Dragonfly paint into the Starkitten Edition as well" do
    black = create(:model, name: "Dragonfly Black")
    starkitten = create(:model, name: "Dragonfly Starkitten Edition")
    hangar_sync("Dragonfly - Coalfire Paint")

    PaintsImporter.new.run

    assert_equal ["Coalfire"], black.paints.pluck(:name)
    assert_equal ["Coalfire"], starkitten.paints.pluck(:name)
  end

  test "#run imports a series paint into the models that are still missing it" do
    aurora_cl = create(:model, name: "Aurora Mk I CL")
    aurora_es = create(:model, name: "Aurora Mk I ES")
    create(:model_paint, model: aurora_cl, name: "Dread Pirate")
    hangar_sync("Aurora Mk I - Dread Pirate Paint")

    results = PaintsImporter.new.run

    assert_equal ["Dread Pirate"], aurora_es.paints.pluck(:name)
    assert_equal 1, results[:new][:count]
    assert_equal 1, results[:existing][:count]
  end

  test "#run for a single model reports an unmapped source name as a missing model" do
    nova = create(:model, name: "Nova Tank")
    hangar_sync("Nova - Sandstorm Paint")

    results = PaintsImporter.new(model: nova).run

    assert_equal 1, results[:model_not_found][:count]
    assert_empty nova.paints
  end

  test "#run for a single model ignores unmapped source names of other models" do
    nova = create(:model, name: "Nova Tank")
    hangar_sync("Sunburst - Sandstorm Paint")

    results = PaintsImporter.new(model: nova).run

    assert_equal 0, results[:model_not_found][:count]
    assert_empty nova.paints
  end

  test "#run for a single model ignores a source name that resolves to another model" do
    nova_tank = create(:model, name: "Nova Tank")
    nova = create(:model, name: "Nova")
    hangar_sync("Nova - Sandstorm Paint")

    results = PaintsImporter.new(model: nova_tank).run

    assert_equal 0, results[:model_not_found][:count]
    assert_empty nova_tank.paints
    assert_empty nova.paints
  end

  test "#run files the older Constellation Invictus names under the current ones" do
    andromeda = create(:model, name: "Constellation Mk IV Andromeda")
    hangar_sync(
      "Constellation - 2950 Invictus Dark Green Paint",
      "Constellation Mk IV - Dark Green Paint",
      "2950 Invictus Constellation Blue and Gold",
      "Constellation Mk IV - Invictus Blue and Gold Paint"
    )

    PaintsImporter.new.run

    assert_equal ["Dark Green", "Invictus Blue and Gold"], andromeda.paints.order(:name).pluck(:name)
  end

  test "#run files the year-last Best in Show names under the hangar's year-first one" do
    carrack = create(:model, name: "Carrack")
    hangar_sync(
      "Carrack - 2952 Best in Show Paint",
      "Carrack - Red Alert Paint",
      "Carrack - Best in Show 2952 (Red Alert) Paint"
    )

    PaintsImporter.new.run

    assert_equal ["2952 Best in Show"], carrack.paints.pluck(:name)
  end

  test "#run gives every Best in Show year one capitalisation" do
    f8c = create(:model, name: "F8C Lightning")
    hangar_sync(
      "F8C Lightning - 2954 Best In Show Paint",
      "F8C Lightning - Best in Show 2954 Paint"
    )

    PaintsImporter.new.run

    assert_equal ["2954 Best in Show"], f8c.paints.pluck(:name)
  end

  test "#run files a paint's other spellings under the name the hangar uses" do
    phoenix = create(:model, name: "Constellation Mk IV Phoenix")
    hangar_sync(
      "Constellation Mk IV - Heron Black Paint",
      "Constellation Mk IV - Black Heron Paint",
      "Constellation Mk IV - Auspicious Red Monkey Paint",
      "Constellation Mk IV - 2952 Auspicious Red Paint"
    )

    PaintsImporter.new.run

    assert_equal ["Auspicious Red Monkey", "Heron Black"], phoenix.paints.order(:name).pluck(:name)
  end

  test "#run files the unprefixed Aurora blue paints under the Aurora Mk I" do
    aurora_mr = create(:model, name: "Aurora Mk I MR")
    hangar_sync("Aurora Electric Blue Paint", "Aurora Shocking Blue Paint")

    PaintsImporter.new.run

    assert_equal ["Electric Blue", "Shocking Blue"], aurora_mr.paints.order(:name).pluck(:name)
  end

  test "#run files the HM6 series paints under each vehicle's own name" do
    ships = ["HM6 Auxilia", "HM6 Ballista", "HM6 Centurion", "HM6 Spartan"].to_h do |name|
      [name, create(:model, name:)]
    end
    hangar_sync("HM6 - Beachhead Paint", "HM6 - Polar Paint", "HM6 - Dunestalker Paint")

    PaintsImporter.new.run

    names = ships.transform_values { |ship| ship.paints.order(:name).pluck(:name) }

    assert_equal ["Beachhead Camo", "Polar Camo"], names["HM6 Auxilia"]
    assert_equal ["Ballista Dunestalker", "Beachhead Camo", "Polar Camo"], names["HM6 Ballista"]
    assert_equal ["Beachhead", "Polar Camo"], names["HM6 Centurion"]
    assert_equal ["Beachhead Camo", "Polar"], names["HM6 Spartan"]
  end

  test "#run files the pre-rename HM6 and MPUV Tractor names under the current models" do
    centurion = create(:model, name: "HM6 Centurion")
    spartan = create(:model, name: "HM6 Spartan")
    mpuv = create(:model, name: "MPUV")
    hangar_sync("Centurion - Ice Storm Paint", "Spartan Paint - Polar", "MPUV Tractor  - Sunlight Paint")

    PaintsImporter.new.run

    assert_equal ["Ice Storm"], centurion.paints.pluck(:name)
    assert_equal ["Polar"], spartan.paints.pluck(:name)
    assert_equal ["Sunlight"], mpuv.paints.pluck(:name)
  end

  {
    "ATLS" => ["ATLS", "ATLS GEO", "ATLS GEO IKTI", "ATLS IKTI", "ATLS IKTI Akuma"],
    "Aurora Mk I" => ["Aurora Mk I CL", "Aurora Mk I SE"],
    "Cutlass Black" => ["Cutlass Black", "Cutlass Steel"],
    "Cyclone" => ["Cyclone", "Cyclone AA", "Cyclone MT", "Cyclone RC", "Cyclone RN", "Cyclone TR"],
    "F7C Hornet Mk I" => ["F7C Hornet Mk I", "F7A Hornet Mk I", "F7C-M Super Hornet Mk I"],
    "F8C" => ["F8C Lightning", "F8C Lightning Executive Edition", "F8A Lightning"],
    "F8C Lightning" => ["F8C Lightning", "F8C Lightning Executive Edition", "F8A Lightning"],
    "Gladius" => ["Gladius", "Gladius Valiant", "Gladius Pirate Edition"],
    "Golem" => ["Golem", "Golem OX"],
    "Hornet Mk II" => ["F7C Hornet Mk II", "F7A Hornet Mk II", "F7C-M Super Hornet Mk II"],
    "Nox" => ["Nox", "Nox Kue"],
    "Prowler" => ["Prowler", "Prowler Utility"],
    "Pulse" => ["Pulse", "Pulse LX"],
    "Razor" => ["Razor", "Razor EX", "Razor LX"],
    "Scorpius" => ["Scorpius", "Scorpius Antares"],
    "Storm" => ["Storm", "Storm AA"],
    "Wolf" => ["L-21 Wolf", "L-22 Alpha Wolf"]
  }.each do |source_name, model_names|
    test "#run gives every ship of the #{source_name} series the store image" do
      paints = model_names.map { |name| create(:model_paint, model: create(:model, name:), name: "Test Stripe") }
      hangar_sync("#{source_name} - Test Stripe Paint")

      assert_no_difference("ModelPaint.count") { PaintsImporter.new.run }

      paints.each { |paint| assert paint.reload.store_image.attached?, paint.name_with_model }
    end
  end

  test "#run fills a variant's paint under the game's spelling instead of adding a second one" do
    {
      "Aurora Mk I SE" => ["Aurora Mk I - Operation Pitchfork Paint", "Pitchfork"],
      "L-22 Alpha Wolf" => ["Wolf - Liberty Paint", "\"Liberty\""],
      "Razor EX" => ["Razor - Mirai Racing Paint", "Racing"],
      "Scorpius Antares" => ["Scorpius - Stormcloud Paint", "Storm Cloud"]
    }.each do |model_name, (skin, paint_name)|
      paint = create(:model_paint, model: create(:model, name: model_name), name: paint_name)
      hangar_sync(skin)

      PaintsImporter.new.run

      assert_equal [paint_name], paint.model.paints.pluck(:name)
      assert paint.reload.store_image.attached?, paint.name_with_model
    end
  end

  test "#run keeps a paint only the F7A Mk II can wear off the other Hornets" do
    f7a = create(:model, name: "F7A Hornet Mk II")
    f7c = create(:model, name: "F7C Hornet Mk II")
    hangar_sync("F7A Hornet Mk II - Simoom Paint")

    PaintsImporter.new.run

    assert_equal ["Simoom"], f7a.paints.pluck(:name)
    assert_empty f7c.paints
  end

  test "#run never fetches a picture from outside RSI's image hosts" do
    paint = create(:model_paint, model: create(:model, name: "Arrow"), name: "Twilight")
    internal = stub_request(:get, "http://127.0.0.1:8080/health.jpg").to_return(status: 200, body: "internal")
    create(
      :import,
      :hangar_sync,
      input: [{"type" => "skin", "name" => "Arrow - Twilight Paint", "image" => "http://127.0.0.1:8080/health.jpg"}]
    )

    PaintsImporter.new.run

    assert_not_requested internal
    refute paint.reload.store_image.attached?
  end
end
