# frozen_string_literal: true

require "test_helper"
require "aws-sdk-s3"
require "vips"

module ScData
  class ShipViewsImportJobTest < ActiveJob::TestCase
    SETTINGS = {
      endpoint: "https://example.invalid",
      access_key_id: "key",
      secret_access_key: "secret",
      bucket: "fltyrd-sc"
    }.freeze

    PATH = "crusader/ares-inferno"
    PNG = Rails.root.join("test/fixtures/files/test.png").binread
    HOLO = Rails.root.join("test/fixtures/holo/plain.gltf").binread
    GLB = Rails.root.join("test/fixtures/holo/plain.glb").binread
    # A USDZ is a zip archive; its local file header is all the type detection reads.
    USDZ = "PK\x03\x04#{"\0" * 60}".b
    HARDPOINTS = {
      entity: "AEGS_Gladius", state: "flight", frame: "gltf-y-up", units: "m",
      ports: [{name: "hardpoint_gun_nose", parent: nil, helper: true, position: [0.0, -1.17, -10.59], rotation: [0, 0, 0, 1],
               flags: "editable", editable: true, types: [{type: "WeaponGun", subTypes: "Gun"}],
               defaultItem: "mount_gimbal_s3", stripped: true}]
    }.to_json
    DOORS = {
      entity: "AEGS_Gladius", frame: "gltf-y-up", units: "m",
      doors: [{id: "hardpoint_door_rear", kind: "hatch", port: "hardpoint_door_rear", position: [0, -0.4, 10.6], hullState: "closed",
               duration_s: 3.0, obb_closed: {center: [0, -0.8, 10.7], axes: [[1, 0, 0], [0, 1, 0], [0, 0, 1]], half_size: [1.9, 1.5, 1.0]},
               parts: [{object: "RearDoor", motion: {type: "slide", keyframes: [
                 {t: 0.0, translation: [0, 0, 0], rotation: [0, 0, 0, 1]},
                 {t: 1.0, translation: [0, -2.0, 0], rotation: [0, 0, 0, 1]}
               ]}}]}]
    }.to_json

    setup do
      Sidekiq::Worker.clear_all

      @model = create(:model)
      @objects = {}
      @client = Aws::S3::Client.new(stub_responses: true)
      @client.stub_responses(:get_object, ->(context) {
        body = @objects[context.params[:key].delete_prefix("ship-views/")]
        body ? {body:} : "NoSuchKey"
      })

      store = ::ScData::ShipViewsStore.new(client: @client, settings: SETTINGS)
      ::ScData::ShipViewsStore.stubs(:configured?).returns(true)
      ::ScData::ShipViewsStore.stubs(:new).returns(store)
    end

    private def publish(files, digest: "listing-1", slug: @model.slug, sc_key: nil)
      @objects["index.json"] = {ships: {PATH => {slug:, scKey: sc_key, files: digest, updatedAt: "2026-10-16T00:00:00Z"}.compact}}.to_json
      @objects["#{PATH}/files.json"] = {
        slug:, path: PATH, concept: false,
        files: files.to_h { |name, content| [name, {md5: Digest::MD5.hexdigest(content), size: content.bytesize}] }
      }.to_json
      files.each { |name, content| @objects["#{PATH}/#{name}"] = content }
    end

    private def fetched
      @client.api_requests
        .select { |request| request[:operation_name] == :get_object }
        .map { |request| request[:params][:key].delete_prefix("ship-views/#{PATH}/") }
    end

    private def perform(*)
      ::ScData::ShipViewsImportJob.new.perform(*)
      @model.reload
    end

    test "attaches each render to its field" do
      publish({"flight_top.png" => PNG, "landed_side_colored.png" => PNG, "landed_holo.gltf" => HOLO})

      perform

      assert @model.top_view.attached?
      assert @model.landed_port_view_colored.attached?
      assert @model.landed_holo.attached?
      assert_equal "flight_top.png", @model.top_view.filename.to_s
      assert_equal "listing-1", @model.ship_views_digest
      assert_equal Digest::MD5.hexdigest(PNG), @model.ship_view_md5s["top_view"]
    end

    test "leaves a paint's renders off the ship" do
      publish({"flight_top.png" => PNG, "paints/m60-black-gold-gold/flight_angled_colored.png" => PNG})

      perform

      assert @model.top_view.attached?
      assert_not @model.angled_view_colored.attached?
      assert_not_includes @model.ship_view_md5s.keys, "angled_view_colored"
      assert_not_includes fetched, "paints/m60-black-gold-gold/flight_angled_colored.png"
    end

    test "measures the holos and builds the views' representations without cropping them" do
      publish({"flight_top.png" => PNG, "flight_front.png" => PNG, "flight_holo.gltf" => HOLO})

      perform

      assert_empty TrimAttachmentJob.jobs
      assert_equal ["holo"], MeasureHoloJob.jobs.map { |job| job["args"].second }
      assert_nil @model.holo.blob.metadata[:trimmed]
      assert_equal [@model.front_view.blob.id, @model.top_view.blob.id].sort,
        PreprocessRepresentationsJob.jobs.map { |job| job["args"].first }.sort
    end

    test "keeps a render with transparent padding as it was published" do
      padded = Vips::Image.black(200, 150, bands: 4).cast(:uchar)
        .insert(Vips::Image.black(100, 40, bands: 3).new_from_image([255, 0, 0]).bandjoin(255).cast(:uchar), 50, 55)
        .write_to_buffer(".png")
      publish({"flight_top.png" => padded})

      perform

      assert_equal padded, @model.top_view.blob.download
      assert_equal [@model.top_view.blob.id], PreprocessRepresentationsJob.jobs.map { |job| job["args"].first }
    end

    test "attaches a render only once its bytes are in storage" do
      publish({"flight_top.png" => PNG})
      ActiveStorage::Blob.any_instance.stubs(:upload_without_unfurling).raises(Aws::S3::Errors::InternalError.new(nil, "down"))
      Appsignal.stubs(:report_error)

      perform

      assert_not @model.top_view.attached?
    end

    test "skips a ship whose listing has not changed" do
      @model.update!(ship_views_digest: "listing-1")
      publish({"flight_top.png" => PNG})

      perform

      assert_not @model.top_view.attached?
      assert_equal ["ship-views/index.json"], @client.api_requests.map { |request| request[:params][:key] }
    end

    test "a forced run reads a ship whose listing has not changed" do
      @model.update!(ship_views_digest: "listing-1")
      publish({"flight_top.png" => PNG})

      perform(nil, false, true)

      assert @model.top_view.attached?
    end

    test "skips an unknown slug and carries on" do
      publish({"flight_top.png" => PNG}, slug: "no-such-ship")

      assert_nothing_raised { perform }
      assert_not @model.top_view.attached?
    end

    test "finds a model by its RSI slug when ours carries the manufacturer" do
      @model.update_columns(slug: "rsi-arrastra", rsi_slug: "arrastra")
      publish({"flight_top.png" => PNG}, slug: "arrastra")

      perform

      assert @model.top_view.attached?
    end

    test "finds a model by its game-file key before its slug" do
      other = create(:model)
      @model.update_columns(sc_key: "RSI_Arrastra")
      publish({"flight_top.png" => PNG}, slug: other.slug, sc_key: "RSI_Arrastra")

      perform

      assert @model.top_view.attached?
      assert_not other.reload.top_view.attached?
    end

    test "falls back to the slug for a game-file key no model has" do
      publish({"flight_top.png" => PNG}, sc_key: "RSI_Unknown")

      perform

      assert @model.top_view.attached?
    end

    test "matches no model on a game-file key two models share" do
      @model.update_columns(sc_key: "RSI_Arrastra")
      create(:model).update_columns(sc_key: "RSI_Arrastra")
      publish({"flight_top.png" => PNG}, slug: "no-such-ship", sc_key: "RSI_Arrastra")

      perform

      assert_not @model.top_view.attached?
    end

    test "syncs one model listed under its RSI slug" do
      @model.update_columns(slug: "rsi-arrastra", rsi_slug: "arrastra")
      publish({"flight_top.png" => PNG}, slug: "arrastra")

      perform(@model.id)

      assert @model.top_view.attached?
    end

    test "does not fetch a render it imported before" do
      # Cropped since, so its blob no longer carries the listed md5.
      @model.top_view.attach(io: StringIO.new("cropped"), filename: "flight_top.png")
      @model.update!(ship_view_md5s: {"top_view" => Digest::MD5.hexdigest(PNG)})
      blob = @model.top_view.blob
      publish({"flight_top.png" => PNG, "flight_front.png" => PNG})

      perform

      assert_equal ["index.json", "files.json", "flight_front.png"], fetched.map { |key| File.basename(key) }
      assert_equal blob, @model.top_view.blob
      assert @model.front_view.attached?
    end

    # A view uploaded through the admin before the bucket existed is the same
    # file, so the first import leaves it alone.
    test "does not replace an attachment with the same checksum" do
      @model.top_view.attach(io: StringIO.new(PNG), filename: "top.png")
      blob = @model.top_view.blob
      publish({"flight_top.png" => PNG})

      perform

      assert_equal blob, @model.top_view.blob
      assert_equal Digest::MD5.hexdigest(PNG), @model.ship_view_md5s["top_view"]
    end

    test "fetches a render again whose file never reached storage" do
      @model.top_view.attach(io: StringIO.new(PNG), filename: "flight_top.png")
      @model.update!(ship_view_md5s: {"top_view" => Digest::MD5.hexdigest(PNG)})
      @model.top_view.blob.service.delete(@model.top_view.blob.key)
      publish({"flight_top.png" => PNG})

      perform(@model.id)

      assert_includes fetched, "flight_top.png"
      assert_equal PNG, @model.top_view.download
    end

    test "fetches a render again whose checksum matches but whose file is missing" do
      @model.top_view.attach(io: StringIO.new(PNG), filename: "top.png")
      @model.top_view.blob.service.delete(@model.top_view.blob.key)
      publish({"flight_top.png" => PNG})

      perform

      assert_includes fetched, "flight_top.png"
      assert_equal PNG, @model.top_view.download
    end

    test "replaces a render that changed" do
      @model.update!(ship_view_md5s: {"top_view" => "old"}, ship_views_digest: "listing-0")
      @model.top_view.attach(io: StringIO.new("old"), filename: "top.png")
      publish({"flight_top.png" => PNG})

      perform

      assert_equal Digest::MD5.hexdigest(PNG), Digest::MD5.hexdigest(@model.top_view.download)
    end

    test "never detaches a field the listing does not mention" do
      @model.front_view.attach(io: StringIO.new(PNG), filename: "front.png")
      publish({"flight_top.png" => PNG})

      perform

      assert @model.front_view.attached?
    end

    test "keeps the old digest when a render does not match its md5" do
      publish({"flight_top.png" => PNG, "flight_front.png" => PNG})
      @objects["#{PATH}/flight_top.png"] = "truncated"

      perform

      assert_not @model.top_view.attached?
      assert @model.front_view.attached?
      assert_nil @model.ship_views_digest
    end

    test "keeps the rest of a ship when one render cannot be fetched" do
      publish({"flight_top.png" => PNG, "flight_front.png" => PNG})
      @objects.delete("#{PATH}/flight_top.png")
      ::ScData::ShipViewsStore.any_instance.stubs(:sleep)

      perform

      assert_not @model.top_view.attached?
      assert @model.front_view.attached?
      assert_nil @model.ship_views_digest
      assert_nil @model.ship_view_md5s["top_view"]
    end

    test "attaches the hull holo of every state and stores the hardpoint transforms" do
      publish({
        "flight_holo_hull.glb" => HOLO,
        "extended_holo_hull.glb" => HOLO,
        "landed_holo_hull.glb" => HOLO,
        "flight_hardpoints.json" => HARDPOINTS
      })

      perform

      assert_equal "flight_holo_hull.glb", @model.holo_hull.filename.to_s
      assert_equal "extended_holo_hull.glb", @model.extended_holo_hull.filename.to_s
      assert_equal "landed_holo_hull.glb", @model.landed_holo_hull.filename.to_s
      assert_not @model.extended_holo.attached?
      assert_not @model.landed_holo.attached?
      assert_equal JSON.parse(HARDPOINTS), @model.hardpoint_transforms
      assert_equal Digest::MD5.hexdigest(HARDPOINTS), @model.ship_view_md5s["hardpoint_transforms"]
      assert_equal "listing-1", @model.ship_views_digest
      assert_empty MeasureHoloJob.jobs
    end

    test "attaches the textured hull of every state" do
      publish({
        "flight_textured_hull.glb" => GLB,
        "extended_textured_hull.glb" => GLB,
        "landed_textured_hull.glb" => GLB
      })

      perform

      assert_equal "flight_textured_hull.glb", @model.holo_textured_hull.filename.to_s
      assert_equal "extended_textured_hull.glb", @model.extended_holo_textured_hull.filename.to_s
      assert_equal "landed_textured_hull.glb", @model.landed_holo_textured_hull.filename.to_s
      assert_not @model.holo_textured.attached?
      assert_not @model.holo_hull.attached?
    end

    test "attaches each pose's USDZ under the type AR Quick Look opens" do
      publish({"flight_holo.usdz" => USDZ, "landed_holo.usdz" => USDZ, "extended_holo.usdz" => USDZ})

      perform

      %i[holo_usdz landed_holo_usdz extended_holo_usdz].each do |name|
        assert @model.public_send(name).attached?, name
        assert_equal "model/vnd.usdz+zip", @model.public_send(name).content_type
      end
      assert_equal %w[extended_holo_usdz holo_usdz landed_holo_usdz], @model.ship_view_md5s.keys.sort
      assert_empty MeasureHoloJob.jobs
    end

    test "does not fetch hardpoint transforms it stored before" do
      @model.update!(hardpoint_transforms: JSON.parse(HARDPOINTS), ship_view_md5s: {"hardpoint_transforms" => Digest::MD5.hexdigest(HARDPOINTS)})
      publish({"flight_hardpoints.json" => HARDPOINTS})

      perform(@model.id)

      assert_equal ["index.json", "files.json"], fetched.map { |key| File.basename(key) }
    end

    test "replaces hardpoint transforms that changed" do
      @model.update!(hardpoint_transforms: {"ports" => []}, ship_view_md5s: {"hardpoint_transforms" => "old"})
      publish({"flight_hardpoints.json" => HARDPOINTS})

      perform

      assert_equal "hardpoint_gun_nose", @model.hardpoint_transforms["ports"].first["name"]
    end

    test "keeps the rest of a ship when the hardpoint transforms cannot be read" do
      publish({"flight_front.png" => PNG, "flight_hardpoints.json" => "{\"entity\": \"AEGS_Gladius\"}"})

      perform

      assert @model.front_view.attached?
      assert_nil @model.hardpoint_transforms
      assert_nil @model.ship_view_md5s["hardpoint_transforms"]
      assert_nil @model.ship_views_digest
    end

    test "stores the cargo grids and the built-in items beside the ports" do
      transforms = JSON.parse(HARDPOINTS)
      transforms["ports"] << {"name" => "hardpoint_thruster_main", "position" => [0, 0, 5], "rotation" => [0, 0, 0, 1],
                              "editable" => false, "stripped" => false, "hullNode" => "hardpoint_thruster_main", "itemKind" => "thruster"}
      transforms["cargo_grids"] = [{"name" => "hardpoint_cargogrid", "position" => [0, 1, 2], "rotation" => [0, 0, 0, 1],
                                    "size" => [2.5, 1.25, 5.0], "scu" => 16}]
      publish({"flight_hardpoints.json" => transforms.to_json})

      perform

      assert_equal 16, @model.hardpoint_transforms["cargo_grids"].first["scu"]
      assert_equal "thruster", @model.hardpoint_transforms["ports"].last["itemKind"]
    end

    test "keeps the extended export whole, its cargo grids with it" do
      grid = {"name" => "Hardpoint_Cargo", "parentPort" => "hardpoint_cargo_strut_5", "position" => [0, 13.72, 9.41],
              "rotation" => [0.5, 0.5, 0.5, 0.5], "size" => [10.0, 7.5, 10.0], "scu" => 384}
      extended = JSON.parse(HARDPOINTS).merge("state" => "extended", "cargo_grids" => [grid]).to_json
      publish({"flight_hardpoints.json" => HARDPOINTS, "extended_hardpoints.json" => extended})

      perform

      assert_equal JSON.parse(HARDPOINTS), @model.hardpoint_transforms
      assert_equal JSON.parse(extended), @model.extended_hardpoint_transforms
      assert_equal [grid], @model.extended_hardpoint_transforms["cargo_grids"]
      assert_equal Digest::MD5.hexdigest(extended), @model.ship_view_md5s["extended_hardpoint_transforms"]
    end

    test "keeps the stored hardpoint transforms when a cargo grid is malformed" do
      @model.update!(hardpoint_transforms: JSON.parse(HARDPOINTS))
      grid = {"name" => "grid", "position" => [0, 0, 0], "rotation" => [0, 0, 0, 1], "size" => [1, 2, 3]}
      publish({"flight_hardpoints.json" => JSON.parse(HARDPOINTS).merge("cargo_grids" => [grid.merge("size" => [1, 2]), grid.merge("port" => 3)]).to_json})

      perform

      assert_equal JSON.parse(HARDPOINTS), @model.hardpoint_transforms
      assert_nil @model.ship_views_digest
    end

    test "stores the doors of the flight hull holo" do
      publish({"flight_hardpoints.json" => HARDPOINTS, "flight_doors.json" => DOORS})

      perform

      assert_equal JSON.parse(DOORS), @model.holo_doors
      assert_equal Digest::MD5.hexdigest(DOORS), @model.ship_view_md5s["holo_doors"]
      assert_equal "listing-1", @model.ship_views_digest
    end

    test "stores the ports and doors of each pose beside the flight ones" do
      landed = JSON.parse(HARDPOINTS).merge("state" => "landed").to_json
      extended = JSON.parse(HARDPOINTS).merge("state" => "extended").to_json
      publish({
        "flight_hardpoints.json" => HARDPOINTS,
        "landed_hardpoints.json" => landed,
        "landed_doors.json" => DOORS,
        "extended_hardpoints.json" => extended
      })

      perform

      assert_equal JSON.parse(HARDPOINTS), @model.hardpoint_transforms
      assert_equal JSON.parse(landed), @model.landed_hardpoint_transforms
      assert_equal JSON.parse(extended), @model.extended_hardpoint_transforms
      assert_equal JSON.parse(DOORS), @model.landed_holo_doors
      assert_nil @model.holo_doors
      assert_nil @model.extended_holo_doors
      assert_equal Digest::MD5.hexdigest(landed), @model.ship_view_md5s["landed_hardpoint_transforms"]
    end

    test "stores no doors for an export that has none" do
      publish({"flight_hardpoints.json" => HARDPOINTS})

      perform

      assert_nil @model.holo_doors
      assert_not_nil @model.hardpoint_transforms
    end

    test "keeps the stored doors when a door is malformed" do
      door = JSON.parse(DOORS)["doors"].first
      malformed = [
        door.merge("parts" => [{"object" => "RearDoor"}]),
        door.merge("parts" => [nil]),
        door.merge("parts" => [5]),
        door.merge("parts" => [{"object" => "RearDoor", "motion" => "slide"}]),
        door.merge("obb_closed" => {"center" => [0, 0, 0], "axes" => [[1, 0, 0], [0, 1, 0]], "half_size" => [1, 1, 1]}),
        door.merge("obb_closed" => {"center" => [0, 0, 0], "axes" => [[1, 0, 0], [0, 1, 0], [0, 0, 1]]}),
        door.merge("outline" => {"center" => [0, 0, 0], "half_size" => [1, 1, 1]}),
        door.merge("outlineNodes" => ["door_rear_0", 3])
      ]

      malformed.each_with_index do |bad, index|
        @model.update!(holo_doors: JSON.parse(DOORS), ship_views_digest: nil, ship_view_md5s: {})
        publish({"flight_doors.json" => {doors: [bad]}.to_json}, digest: "listing-#{index + 2}")

        perform

        assert_equal JSON.parse(DOORS), @model.holo_doors, bad.inspect
        assert_nil @model.ship_views_digest
      end
    end

    test "keeps the stored hardpoint transforms when a port is malformed" do
      @model.update!(hardpoint_transforms: JSON.parse(HARDPOINTS))
      publish({"flight_hardpoints.json" => {ports: [{name: "hardpoint_gun_nose", position: [0, 0]}]}.to_json})

      perform

      assert_equal JSON.parse(HARDPOINTS), @model.hardpoint_transforms
      assert_nil @model.ship_views_digest
    end

    test "records nothing when the upload fails" do
      publish({"flight_top.png" => PNG})
      ActiveStorage::Blob.any_instance.stubs(:upload_without_unfurling).raises(Aws::S3::Errors::InternalError.new(nil, "down"))
      Appsignal.expects(:report_error)

      perform

      assert_nil @model.ship_views_digest
      assert_empty @model.ship_view_md5s
    end

    test "attaches a field again after it was detached" do
      publish({"flight_top.png" => PNG})
      perform
      @model.top_view.purge
      @model.update!(ship_views_digest: "listing-0")

      perform

      assert @model.top_view.attached?
    end

    test "a forced run leaves a render detached in the admin detached" do
      publish({"flight_top.png" => PNG})
      perform
      @model.top_view.purge

      perform(nil, false, true)

      assert_not @model.reload.top_view.attached?
    end

    test "skips a model two folders claim" do
      publish({"flight_top.png" => PNG})
      index = JSON.parse(@objects["index.json"])
      index["ships"]["crusader/ares-inferno-concept"] = index["ships"][PATH]
      @objects["index.json"] = index.to_json

      perform

      assert_not @model.top_view.attached?
    end

    test "takes the first name in order when two claim one field" do
      publish({"flight_side.png" => "side", "flight_port.png" => PNG})

      perform

      assert_equal "flight_port.png", @model.port_view.filename.to_s
    end

    test "takes the WebP over a PNG of the same render" do
      publish({"flight_angled_colored.png" => "png", "flight_angled_colored.webp" => PNG})

      perform

      assert_equal "flight_angled_colored.webp", @model.angled_view_colored.filename.to_s
    end

    test "logs what it attached" do
      publish({"flight_top.png" => PNG})
      Rails.logger.expects(:info).with("[sc_data] ShipViewsImportJob attached #{@model.slug}: top_view")
      Rails.logger.expects(:info).with("[sc_data] ShipViewsImportJob attached 1 renders to 1 models")
      Rails.logger.stubs(:info).with { |message| !message.to_s.start_with?("[sc_data] ShipViewsImportJob") }

      perform
    end

    test "syncs one model even when its listing has not changed" do
      @model.update!(ship_views_digest: "listing-1")
      publish({"flight_top.png" => PNG})

      perform(@model.id)

      assert @model.top_view.attached?
    end

    test "syncs only the given model" do
      other = create(:model)
      publish({"flight_top.png" => PNG}, slug: other.slug)

      perform(@model.id)

      assert_not other.reload.top_view.attached?
      assert_equal ["ship-views/index.json"], @client.api_requests.map { |request| request[:params][:key] }
    end

    private def publish_paints(paints, maps, listing: "flight_textured.json")
      publish({listing => {paints:}.to_json, **maps})
    end

    test "puts a palette's map on the paint its item is linked to" do
      component = create(:component, category: "paints", sc_key: "paint_gladius_fleetweek_blue_gold", name: "")
      paint = create(:model_paint, model: @model, name: "Invictus Blue and Gold", component:)
      publish_paints(
        {"gladius-fw-blue-gold" => {palette: "palette/gladius_fw_blue_gold", items: ["paint_gladius_fleetweek_blue_gold"], base: "flight_textured_gladius-fw-blue-gold.webp"}},
        {"flight_textured_gladius-fw-blue-gold.webp" => PNG}
      )

      perform

      assert_equal "flight_textured_gladius-fw-blue-gold.webp", paint.reload.holo_texture.filename.to_s
      assert_equal "listing-1", @model.ship_views_digest
    end

    test "puts a paint's occlusion/roughness/metallic map beside its base colour" do
      component = create(:component, category: "paints", sc_key: "paint_gladius_talklikeapirate_metal_red")
      paint = create(:model_paint, model: @model, component:)
      publish_paints(
        {"gladius-talklikeapirate-metal-red" => {
          items: ["paint_gladius_talklikeapirate_metal_red"],
          base: "flight_textured_gladius-talklikeapirate-metal-red.webp",
          orm: "flight_textured_gladius-talklikeapirate-metal-red_orm.webp"
        }},
        {
          "flight_textured_gladius-talklikeapirate-metal-red.webp" => PNG,
          "flight_textured_gladius-talklikeapirate-metal-red_orm.webp" => "orm"
        }
      )

      perform

      paint.reload
      assert_equal "flight_textured_gladius-talklikeapirate-metal-red.webp", paint.holo_texture.filename.to_s
      assert_equal "flight_textured_gladius-talklikeapirate-metal-red_orm.webp", paint.holo_texture_orm.filename.to_s
    end

    test "puts a paint's stencil sheet beside its maps, on the full and the lite listing" do
      component = create(:component, category: "paints", sc_key: "paint_corsair_pirate_skull")
      paint = create(:model_paint, model: @model, component:)
      full = {"corsair-pirate-skull" => {items: ["paint_corsair_pirate_skull"], base: "flight_textured_skull.webp", stencil: "flight_textured_skull_stencil.webp"}}
      lite = {"corsair-pirate-skull" => {items: ["paint_corsair_pirate_skull"], base: "flight_textured_lite_skull.webp", stencil: "flight_textured_lite_skull_stencil.webp"}}
      publish({
        "flight_textured.json" => {paints: full}.to_json,
        "flight_textured_lite.json" => {paints: lite}.to_json,
        "flight_textured_skull.webp" => PNG,
        "flight_textured_skull_stencil.webp" => "stencil",
        "flight_textured_lite_skull.webp" => PNG,
        "flight_textured_lite_skull_stencil.webp" => "lite stencil"
      })

      perform

      paint.reload
      assert_equal "flight_textured_skull_stencil.webp", paint.holo_texture_stencil.filename.to_s
      assert_equal "flight_textured_lite_skull_stencil.webp", paint.holo_texture_stencil_lite.filename.to_s
      assert_equal "listing-1", @model.ship_views_digest
    end

    test "leaves a paint without artwork of its own without a stencil sheet" do
      component = create(:component, category: "paints", sc_key: "paint_corsair_green_black")
      paint = create(:model_paint, model: @model, component:)
      publish_paints(
        {"corsair-green-black" => {items: ["paint_corsair_green_black"], base: "flight_textured_corsair-green-black.webp", stencil: nil}},
        {"flight_textured_corsair-green-black.webp" => PNG}
      )

      perform

      assert paint.reload.holo_texture.attached?
      assert_not paint.holo_texture_stencil.attached?
      assert_equal "listing-1", @model.ship_views_digest
    end

    test "takes back a stencil sheet the palette no longer names" do
      component = create(:component, category: "paints", sc_key: "paint_corsair_pirate_skull")
      paint = create(:model_paint, model: @model, component:)
      paint.holo_texture_stencil.attach(io: StringIO.new("old"), filename: "old_stencil.webp")
      publish_paints(
        {"corsair-pirate-skull" => {items: ["paint_corsair_pirate_skull"], base: "flight_textured_skull.webp", stencil: nil}},
        {"flight_textured_skull.webp" => PNG}
      )

      perform

      assert_not paint.reload.holo_texture_stencil.attached?
    end

    test "keeps the stencil sheet on a paint whose listed sheet is not published, and says so" do
      component = create(:component, category: "paints", sc_key: "paint_corsair_pirate_skull")
      paint = create(:model_paint, model: @model, component:)
      paint.holo_texture_stencil.attach(io: StringIO.new("old"), filename: "old_stencil.webp")
      publish_paints(
        {"corsair-pirate-skull" => {items: ["paint_corsair_pirate_skull"], base: "flight_textured_skull.webp", stencil: "missing_stencil.webp"}},
        {"flight_textured_skull.webp" => PNG}
      )
      Rails.logger.expects(:warn).with { |message| message.include?("missing_stencil.webp") }.at_least_once
      Rails.logger.stubs(:info)

      perform

      assert_equal "old_stencil.webp", paint.reload.holo_texture_stencil.filename.to_s
    end

    test "paints only reads an unchanged ship's paint maps and leaves its renders" do
      component = create(:component, category: "paints", sc_key: "paint_corsair_pirate_skull")
      paint = create(:model_paint, model: @model, component:)
      publish(
        {
          "flight_top.png" => PNG,
          "flight_textured.json" => {paints: {"corsair-pirate-skull" => {items: ["paint_corsair_pirate_skull"], base: "flight_textured_skull.webp", stencil: "flight_textured_skull_stencil.webp"}}}.to_json,
          "flight_textured_skull.webp" => PNG,
          "flight_textured_skull_stencil.webp" => "stencil"
        }
      )
      perform
      paint.holo_texture_stencil.detach
      field = @model.reload.attachment_reflections.keys.find { |name| @model.public_send(name).attached? }
      assert field
      @model.public_send(field).detach

      perform
      assert_not paint.reload.holo_texture_stencil.attached?

      perform(nil, true)

      assert_equal "flight_textured_skull_stencil.webp", paint.reload.holo_texture_stencil.filename.to_s
      assert_not @model.reload.public_send(field).attached?
      assert_equal "listing-1", @model.ship_views_digest
    end

    test "dresses a liveried variant in its palette's stencil sheet" do
      @model.update_columns(rsi_chassis_id: 4242)
      variant = create(:model, rsi_chassis_id: 4242)
      component = create(:component, category: "paints", sc_key: "paint_gladius_valiant", name: "Gladius Valiant Livery")
      create(:hardpoint, parent: variant, component:)
      publish_paints(
        {"gladiusvaliant" => {items: ["paint_gladius_valiant"], base: "flight_textured_gladiusvaliant.webp", stencil: "flight_textured_gladiusvaliant_stencil.webp"}},
        {"flight_textured_gladiusvaliant.webp" => PNG, "flight_textured_gladiusvaliant_stencil.webp" => "stencil"}
      )

      perform

      assert_equal "flight_textured_gladiusvaliant_stencil.webp", variant.reload.holo_texture_stencil.filename.to_s
    end

    test "puts the lite listing's maps on the paint's lite pair" do
      component = create(:component, category: "paints", sc_key: "paint_gladius_pirate")
      paint = create(:model_paint, model: @model, component:)
      publish_paints(
        {"gladiuspirate" => {
          items: ["paint_gladius_pirate"],
          base: "flight_textured_lite_gladiuspirate.webp",
          orm: "flight_textured_lite_gladiuspirate_orm.webp"
        }},
        {
          "flight_textured_lite_gladiuspirate.webp" => PNG,
          "flight_textured_lite_gladiuspirate_orm.webp" => "orm"
        },
        listing: "flight_textured_lite.json"
      )

      perform

      paint.reload
      assert_equal "flight_textured_lite_gladiuspirate.webp", paint.holo_texture_lite.filename.to_s
      assert_equal "flight_textured_lite_gladiuspirate_orm.webp", paint.holo_texture_orm_lite.filename.to_s
      assert_not paint.holo_texture.attached?
      assert_equal "listing-1", @model.ship_views_digest
    end

    test "dresses a variant in the palette its paint slot holds, on the base ship's textured holos" do
      @model.update_columns(rsi_chassis_id: 4242)
      variant = create(:model, rsi_chassis_id: 4242)
      component = create(:component, category: "paints", sc_key: "paint_gladius_valiant", name: "Gladius Valiant Livery")
      create(:hardpoint, parent: variant, component:)
      publish_paints(
        {"gladiusvaliant" => {
          items: ["paint_gladius_valiant"],
          base: "flight_textured_gladiusvaliant.webp",
          orm: "flight_textured_gladiusvaliant_orm.webp"
        }},
        {
          "flight_textured.glb" => GLB,
          "extended_textured.glb" => GLB,
          "landed_textured.glb" => GLB,
          "flight_holo_hull.glb" => GLB,
          "extended_holo_hull.glb" => GLB,
          "landed_holo_hull.glb" => GLB,
          "flight_textured_hull.glb" => GLB,
          "flight_hardpoints.json" => HARDPOINTS,
          "flight_doors.json" => DOORS,
          "flight_textured_gladiusvaliant.webp" => PNG,
          "flight_textured_gladiusvaliant_orm.webp" => "orm"
        }
      )

      perform

      variant.reload
      assert_equal @model.holo_textured.blob, variant.holo_textured.blob
      assert_equal @model.extended_holo_textured.blob, variant.extended_holo_textured.blob
      assert_equal @model.landed_holo_textured.blob, variant.landed_holo_textured.blob
      assert variant.landed_holo_hull.attached?
      assert_equal @model.holo_hull.blob, variant.holo_hull.blob
      assert_equal @model.extended_holo_hull.blob, variant.extended_holo_hull.blob
      assert_equal @model.landed_holo_hull.blob, variant.landed_holo_hull.blob
      assert variant.holo_textured_hull.attached?
      assert_equal @model.holo_textured_hull.blob, variant.holo_textured_hull.blob
      assert_equal JSON.parse(HARDPOINTS), variant.hardpoint_transforms
      assert_equal JSON.parse(DOORS), variant.holo_doors
      assert_equal "flight_textured_gladiusvaliant.webp", variant.holo_texture.filename.to_s
      assert_equal "flight_textured_gladiusvaliant_orm.webp", variant.holo_texture_orm.filename.to_s
      assert_not @model.holo_texture.attached?
    end

    test "dresses a variant from the lite listing on the base ship's lite textured holos" do
      @model.update_columns(rsi_chassis_id: 4242)
      variant = create(:model, rsi_chassis_id: 4242)
      component = create(:component, category: "paints", sc_key: "paint_gladius_valiant", name: "Gladius Valiant Livery")
      create(:hardpoint, parent: variant, component:)
      publish_paints(
        {"gladiusvaliant" => {items: ["paint_gladius_valiant"], base: "flight_textured_lite_gladiusvaliant.webp"}},
        {
          "flight_textured_lite.glb" => GLB,
          "extended_textured_lite.glb" => GLB,
          "landed_textured_lite.glb" => GLB,
          "flight_textured_lite_gladiusvaliant.webp" => PNG
        },
        listing: "flight_textured_lite.json"
      )

      perform

      variant.reload
      assert_equal @model.holo_textured_lite.blob, variant.holo_textured_lite.blob
      assert_equal @model.extended_holo_textured_lite.blob, variant.extended_holo_textured_lite.blob
      assert_equal @model.landed_holo_textured_lite.blob, variant.landed_holo_textured_lite.blob
      assert_equal "flight_textured_lite_gladiusvaliant.webp", variant.holo_texture_lite.filename.to_s
    end

    test "keeps a liveried variant's own port transforms on the base ship's hull" do
      @model.update_columns(rsi_chassis_id: 4242)
      variant = create(:model, rsi_chassis_id: 4242)
      variant.update!(hardpoint_transforms: {"entity" => "AEGS_Gladius_PIR", "ports" => []})
      livery = create(:component, category: "paints", sc_key: "paint_gladius_pirate")
      create(:hardpoint, parent: variant, component: livery)
      publish_paints(
        {"gladiuspirate" => {items: ["paint_gladius_pirate"], base: "flight_textured_gladiuspirate.webp"}},
        {"flight_holo_hull.glb" => GLB, "flight_hardpoints.json" => HARDPOINTS, "flight_textured_gladiuspirate.webp" => PNG}
      )

      perform

      variant.reload
      assert_equal @model.holo_hull.blob, variant.holo_hull.blob
      assert_equal "AEGS_Gladius_PIR", variant.hardpoint_transforms["entity"]
    end

    test "dresses no sibling from a variant that wears a livery itself" do
      @model.update_columns(rsi_chassis_id: 4242)
      create(:hardpoint, parent: @model, component: create(:component, category: "paints", sc_key: "paint_gladius_pirate"))
      sibling = create(:model, rsi_chassis_id: 4242)
      create(:hardpoint, parent: sibling, component: create(:component, category: "paints", sc_key: "paint_gladius_valiant"))
      publish_paints(
        {"gladiusvaliant" => {items: ["paint_gladius_valiant"], base: "flight_textured_gladiusvaliant.webp"}},
        {"flight_textured.glb" => GLB, "flight_textured_gladiusvaliant.webp" => PNG}
      )

      perform

      sibling.reload
      assert_not sibling.holo_textured.attached?
      assert_not sibling.holo_texture.attached?
    end

    test "treats a variant with only a lite livery map as liveried" do
      @model.holo_texture_lite.attach(io: StringIO.new(PNG), filename: "flight_textured_lite_gladiusvaliant.webp")
      publish({"flight_textured_lite.glb" => GLB, "flight_holo_hull.glb" => GLB})

      perform

      assert_not @model.holo_textured_lite.attached?
      assert_not @model.holo_hull.attached?
    end

    test "tries a ship again when its paint maps raise" do
      ::ScData::TexturedPaintsImport.any_instance.stubs(:call).raises(ActiveRecord::RecordInvalid)
      publish({"flight_top.png" => PNG})

      perform

      assert @model.top_view.attached?
      assert_nil @model.ship_views_digest
    end

    test "repaints a liveried variant's paints from its base ship's listing" do
      @model.update_columns(rsi_chassis_id: 4242)
      variant = create(:model, rsi_chassis_id: 4242)
      livery = create(:component, category: "paints", sc_key: "paint_gladius_valiant")
      create(:hardpoint, parent: variant, component: livery)
      component = create(:component, category: "paints", sc_key: "paint_gladius_pirate")
      create(:model_paint, model: @model, name: "Nightbreak", component:)
      paint = create(:model_paint, model: variant, name: "Nightbreak")
      publish_paints(
        {
          "gladiusvaliant" => {items: ["paint_gladius_valiant"], base: "flight_textured_gladiusvaliant.webp"},
          "nightbreak" => {items: ["paint_gladius_pirate"], base: "flight_textured_nightbreak.webp"}
        },
        {"flight_textured_gladiusvaliant.webp" => PNG, "flight_textured_nightbreak.webp" => "nightbreak"}
      )

      perform

      assert_equal "flight_textured_nightbreak.webp", paint.reload.holo_texture.filename.to_s
    end

    test "leaves a variant in its base ship's livery without holos or paint maps of its own" do
      @model.holo_texture.attach(io: StringIO.new(PNG), filename: "flight_textured_gladiuspirate.webp")
      component = create(:component, category: "paints", sc_key: "paint_gladius_pirate")
      paint = create(:model_paint, model: @model, component:)
      publish_paints(
        {"gladiuspirate" => {items: ["paint_gladius_pirate"], base: "flight_textured_gladiuspirate.webp"}},
        {"flight_top.png" => PNG, "flight_textured.glb" => GLB, "flight_holo_hull.glb" => GLB, "landed_holo_hull.glb" => GLB, "flight_textured_gladiuspirate.webp" => PNG}
      )

      perform

      assert @model.top_view.attached?
      assert_not @model.holo_textured.attached?
      assert_not @model.holo_hull.attached?
      assert_not @model.landed_holo_hull.attached?
      assert_not paint.reload.holo_texture.attached?
    end

    test "finds the variant's paint by the name of the one linked on the base ship" do
      component = create(:component, category: "paints", sc_key: "paint_gladius_blue_turquoise", name: "Gladius Foundation Guide Livery")
      create(:model_paint, name: "Foundation Guide", component:)
      paint = create(:model_paint, model: @model, name: "Foundation Guide")
      publish_paints(
        {"gladius-blue-turquoise" => {name: "Gladius Foundation Guide Livery", base: "flight_textured_gladius-blue-turquoise.webp"}},
        {"flight_textured_gladius-blue-turquoise.webp" => PNG}
      )

      perform

      assert paint.reload.holo_texture.attached?
    end

    test "leaves a palette alone that matches no paint" do
      paint = create(:model_paint, model: @model, name: "Timberline")
      publish_paints(
        {"gladius-fw-green-orange" => {name: "", base: "flight_textured_gladius-fw-green-orange.webp"}},
        {"flight_textured_gladius-fw-green-orange.webp" => PNG}
      )

      perform

      assert_not paint.reload.holo_texture.attached?
      assert_not_includes fetched, "flight_textured_gladius-fw-green-orange.webp"
      assert_equal "listing-1", @model.ship_views_digest
    end

    test "does not fetch a paint map it attached before" do
      component = create(:component, category: "paints", sc_key: "paint_gladius_pirate")
      paint = create(:model_paint, model: @model, component:)
      paint.holo_texture.attach(io: StringIO.new(PNG), filename: "flight_textured_gladiuspirate.webp")
      publish_paints(
        {"gladiuspirate" => {items: ["paint_gladius_pirate"], base: "flight_textured_gladiuspirate.webp"}},
        {"flight_textured_gladiuspirate.webp" => PNG}
      )

      perform

      assert_equal ["index.json", "files.json", "flight_textured.json"], fetched.map { |key| File.basename(key) }
    end

    test "tries the ship again when a paint map does not match its md5" do
      component = create(:component, category: "paints", sc_key: "paint_gladius_pirate")
      paint = create(:model_paint, model: @model, component:)
      publish_paints(
        {"gladiuspirate" => {items: ["paint_gladius_pirate"], base: "flight_textured_gladiuspirate.webp"}},
        {"flight_textured_gladiuspirate.webp" => PNG}
      )
      @objects["#{PATH}/flight_textured_gladiuspirate.webp"] = "truncated"

      perform

      assert_not paint.reload.holo_texture.attached?
      assert_nil @model.ship_views_digest
    end

    private def publish_paint_views(slug, entry, renders, **)
      publish({"flight_textured.json" => {paints: {slug => entry}}.to_json, **renders.transform_keys { |name| "paints/#{slug}/#{name}" }}, **)
    end

    private def pirate_paint(model = @model)
      component = Component.find_by(sc_key: "paint_gladius_pirate") || create(:component, category: "paints", sc_key: "paint_gladius_pirate")
      create(:model_paint, model:, name: "Nightbreak", component:)
    end

    PIRATE = {items: ["paint_gladius_pirate"], base: "flight_textured_gladiuspirate.webp"}.freeze

    test "puts each render in a palette's folder on the paint it stands for" do
      paint = pirate_paint
      publish_paint_views("gladiuspirate", PIRATE, {
        "flight_angled_colored.webp" => PNG, "landed_top.webp" => PNG, "extended_side_colored.png" => PNG
      })

      perform

      paint.reload
      assert_equal "paints-gladiuspirate-flight_angled_colored.webp", paint.angled_view_colored.filename.to_s
      assert paint.landed_top_view.attached?
      assert paint.extended_port_view_colored.attached?
      assert_equal Digest::MD5.hexdigest(PNG), paint.view_md5s["angled_view_colored"]
      assert paint.views_digest.present?
      assert paint.angled_view_colored.blob.metadata[:trimmed]
      assert_not @model.angled_view_colored.attached?
      assert_equal "listing-1", @model.ship_views_digest
    end

    test "takes no holo from a paint's folder" do
      paint = pirate_paint
      publish_paint_views("gladiuspirate", PIRATE, {"flight_holo.glb" => GLB, "flight_top.webp" => PNG})

      perform

      assert paint.reload.top_view.attached?
      assert_not_includes fetched, "paints/gladiuspirate/flight_holo.glb"
      assert_not @model.holo.attached?
    end

    test "puts a palette's renders on the liveried variant's paint of the same name" do
      @model.update_columns(rsi_chassis_id: 4242)
      variant = create(:model, rsi_chassis_id: 4242)
      create(:hardpoint, parent: variant, component: create(:component, category: "paints", sc_key: "paint_gladius_valiant"))
      own = pirate_paint
      variant_paint = create(:model_paint, model: variant, name: "Nightbreak")
      publish(
        {
          "flight_textured.json" => {paints: {
            "gladiusvaliant" => {items: ["paint_gladius_valiant"], base: "flight_textured_gladiusvaliant.webp"},
            "gladiuspirate" => PIRATE
          }}.to_json,
          "paints/gladiuspirate/flight_angled_colored.webp" => PNG
        }
      )

      perform

      assert own.reload.angled_view_colored.attached?
      assert variant_paint.reload.angled_view_colored.attached?
    end

    test "does not fetch a paint's unchanged renders again" do
      pirate_paint
      publish_paint_views("gladiuspirate", PIRATE, {"flight_top.webp" => PNG})
      perform
      @client.api_requests.clear

      perform(nil, true)

      assert_not_includes fetched, "paints/gladiuspirate/flight_top.webp"
    end

    test "keeps a view uploaded by hand over a paint's unchanged render" do
      paint = pirate_paint
      publish_paint_views("gladiuspirate", PIRATE, {"flight_top.webp" => PNG})
      perform
      paint.reload.top_view.attach(io: StringIO.new("by hand"), filename: "by-hand.png", content_type: "image/png")

      perform(@model.id)

      assert_equal "by-hand.png", paint.reload.top_view.filename.to_s
    end

    test "keeps a view uploaded by hand before the paint's first import" do
      paint = pirate_paint
      paint.top_view.attach(io: StringIO.new("by hand"), filename: "by-hand.png", content_type: "image/png")
      publish_paint_views("gladiuspirate", PIRATE, {"flight_top.webp" => PNG, "flight_port.webp" => PNG})

      perform

      paint.reload
      assert_equal "by-hand.png", paint.top_view.filename.to_s
      assert paint.port_view.attached?
      assert_not_includes fetched, "paints/gladiuspirate/flight_top.webp"
      assert_not_includes paint.view_md5s.keys, "top_view"
    end

    test "fills a hand-uploaded view once it is detached" do
      paint = pirate_paint
      paint.top_view.attach(io: StringIO.new("by hand"), filename: "by-hand.png", content_type: "image/png")
      publish_paint_views("gladiuspirate", PIRATE, {"flight_top.webp" => PNG})
      perform
      paint.reload.top_view.purge

      perform(nil, true)

      assert_equal "paints-gladiuspirate-flight_top.webp", paint.reload.top_view.filename.to_s
    end

    test "takes a paint two palettes stand for from the first one only" do
      paint = pirate_paint
      publish(
        {
          "flight_textured.json" => {paints: {"gladiuspirate" => PIRATE, "gladiuspirate-alt" => PIRATE}}.to_json,
          "paints/gladiuspirate/flight_top.webp" => PNG,
          "paints/gladiuspirate-alt/flight_top.webp" => "alt"
        }
      )
      Rails.logger.expects(:warn).with("[sc_data] ShipViewsImportJob #{PATH}/paints/gladiuspirate-alt: #{paint.slug} is taken by another palette, skipped")
      Rails.logger.stubs(:warn).with { |message| !message.to_s.include?("taken by another palette") }

      perform

      assert_equal "paints-gladiuspirate-flight_top.webp", paint.reload.top_view.filename.to_s
      assert_not_includes fetched, "paints/gladiuspirate-alt/flight_top.webp"
    end

    test "brings a paint's detached render back when the ship is synced" do
      paint = pirate_paint
      publish_paint_views("gladiuspirate", PIRATE, {"flight_top.webp" => PNG})
      perform
      paint.reload.top_view.purge

      perform(nil, true)
      assert_not paint.reload.top_view.attached?

      perform(@model.id)

      assert paint.reload.top_view.attached?
    end

    test "logs a paint folder that matches no palette or no paint, and attaches nothing" do
      publish(
        {
          "flight_textured.json" => {paints: {"gladiuspirate" => PIRATE}}.to_json,
          "paints/gladiuspirate/flight_top.webp" => PNG,
          "paints/unlisted/flight_top.webp" => PNG
        }
      )
      Rails.logger.expects(:warn).with("[sc_data] ShipViewsImportJob #{PATH}/paints/unlisted: no palette unlisted in flight_textured.json")
      Rails.logger.expects(:info).with("[sc_data] ShipViewsImportJob #{PATH}/paints/gladiuspirate: matches no paint of #{@model.slug}")
      Rails.logger.stubs(:info).with { |message| !message.to_s.include?("paints/") }
      Rails.logger.stubs(:warn).with { |message| !message.to_s.include?("paints/") }

      perform

      assert_empty fetched.grep(%r{\Apaints/})
      assert_equal "listing-1", @model.ship_views_digest
    end

    test "tries the ship again when a paint's render does not match its md5" do
      paint = pirate_paint
      publish_paint_views("gladiuspirate", PIRATE, {"flight_top.webp" => PNG})
      @objects["#{PATH}/paints/gladiuspirate/flight_top.webp"] = "truncated"

      perform

      assert_not paint.reload.top_view.attached?
      assert_nil paint.views_digest
      assert_nil @model.ship_views_digest
    end

    test "paints only takes an unchanged ship's paint renders in" do
      paint = pirate_paint
      publish_paint_views("gladiuspirate", PIRATE, {"flight_top.webp" => PNG}, digest: "listing-1")
      @model.update_columns(ship_views_digest: "listing-1")

      perform(nil, true)

      assert paint.reload.top_view.attached?
    end

    test "does nothing without a bucket" do
      ::ScData::ShipViewsStore.stubs(:configured?).returns(false)
      ::ScData::ShipViewsStore.expects(:new).never

      perform
    end

    test "is scheduled" do
      schedule = YAML.safe_load(ERB.new(Rails.root.join("config/sidekiq_schedule.yml").read).result)

      assert_equal "ScData::ShipViewsImportJob", schedule.dig("sc_data_ship_views_import_job", "class")
    end
  end
end
