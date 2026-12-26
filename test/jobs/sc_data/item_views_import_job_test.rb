# frozen_string_literal: true

require "test_helper"
require "aws-sdk-s3"

module ScData
  class ItemViewsImportJobTest < ActiveJob::TestCase
    SETTINGS = {
      endpoint: "https://example.invalid",
      access_key_id: "key",
      secret_access_key: "secret",
      bucket: "fltyrd-sc"
    }.freeze

    PNG = Rails.root.join("test/fixtures/files/test.png").binread
    HOLO = Rails.root.join("test/fixtures/holo/plain.gltf").binread

    setup do
      @component = create(:component, sc_key: "pwr_acom_s01_standby")
      @equipment = create(:equipment, sc_key: "behr_rifle_ballistic_01")
      @objects = {}
      @index = {}
      @client = Aws::S3::Client.new(stub_responses: true)
      @client.stub_responses(:get_object, ->(context) {
        body = @objects[context.params[:key].delete_prefix("item-views/")]
        body ? {body:} : "NoSuchKey"
      })

      store = ::ScData::ItemViewsStore.new(client: @client, settings: SETTINGS)
      ::ScData::ItemViewsStore.stubs(:configured?).returns(true)
      ::ScData::ItemViewsStore.stubs(:new).returns(store)
    end

    private def publish(sc_key, files, digest: "listing-1")
      @index[sc_key] = {files: digest, kind: "components", category: "weapons", updatedAt: "2026-10-23T00:00:00Z"}
      @objects["index.json"] = {items: @index}.to_json
      @objects["#{sc_key}/files.json"] = {
        files: files.to_h { |name, content| [name, {md5: Digest::MD5.hexdigest(content), size: content.bytesize}] }
      }.to_json
      files.each { |name, content| @objects["#{sc_key}/#{name}"] = content }
    end

    private def fetched
      @client.api_requests
        .select { |request| request[:operation_name] == :get_object }
        .map { |request| request[:params][:key] }
        .reject { |key| key.start_with?("item-views/cargo_containers/") }
        .map { |key| File.basename(key) }
    end

    private def perform(*)
      ::ScData::ItemViewsImportJob.new.perform(*)
      @component.reload
      @equipment.reload
    end

    test "attaches a component's renders by its game-file key" do
      publish(@component.sc_key, {"angled.png" => PNG, "angled_rear.png" => PNG, "holo.gltf" => HOLO, "holo_textured.gltf" => HOLO})

      perform

      assert @component.angled_view.attached?
      assert @component.angled_rear_view.attached?
      assert @component.holo.attached?
      assert @component.holo_textured.attached?
      assert_equal "listing-1", @component.item_views_digest
      assert_equal Digest::MD5.hexdigest(PNG), @component.item_view_md5s["angled_view"]
    end

    test "records a run over every item, with the render that did not match" do
      publish(@component.sc_key, {"angled.png" => PNG})
      @objects["#{@component.sc_key}/angled.png"] = "not the listed file"

      perform

      import = Imports::ScData::ItemViewsImport.last

      assert_predicate import, :finished?
      assert_equal ["#{@component.sc_key}/angled.png does not match its listed md5, skipped"], import.output["problems"]
      assert_equal [1, 1], import.progress.values_at("done", "total")
    end

    test "records no run for a single item" do
      publish(@component.sc_key, {"angled.png" => PNG})

      assert_no_difference -> { Import.count } do
        perform("Component", @component.id)
      end
      assert @component.angled_view.attached?
    end

    test "attaches a cargo container's renders once the build's mapping names it" do
      publish("crate_metal_8scu", {"holo_textured.gltf" => HOLO, "angled.png" => PNG})
      @objects["cargo_containers/#{::ScData::Source.current.version}.json"] = {
        containers: [{key: "crate_metal_8scu", name: "Metal Crate, 8 SCU", size: 8, default: true, commodities: []}]
      }.to_json

      perform

      container = CargoContainer.find_by!(sc_key: "crate_metal_8scu")
      assert container.holo_textured.attached?
      assert container.angled_view.attached?
    end

    test "attaches a cargo frame's renders once an item names it" do
      publish("missile_frame_s1_1_a", {"holo_textured.gltf" => HOLO})

      perform
      assert_empty CargoFrame.all

      @component.update!(cargo_frame: "missile_frame_s1_1_a")
      perform

      assert CargoFrame.find_by!(sc_key: "missile_frame_s1_1_a").holo_textured.attached?
    end

    test "still takes in the rest where the mapping cannot be read" do
      publish(@component.sc_key, {"angled.png" => PNG})
      @objects["cargo_containers/#{::ScData::Source.current.version}.json"] = "not json"

      perform

      assert @component.angled_view.attached?
    end

    test "attaches equipment's renders by its game-file key" do
      publish(@equipment.sc_key, {"top.png" => PNG, "starboard.png" => PNG})

      perform

      assert @equipment.top_view.attached?
      assert @equipment.starboard_view.attached?
    end

    test "attaches a worn item's rig for a body it knows, and skips one for a body it does not" do
      publish(@equipment.sc_key, {"rigged_male.glb" => HOLO, "rigged_female.glb" => HOLO, "rigged_vanduul.glb" => HOLO})

      perform

      assert @equipment.holo_rigged_male.attached?
      assert @equipment.holo_rigged_female.attached?
      assert_not_includes fetched, "rigged_vanduul.glb"
    end

    test "attaches a worn item's painted rig for each body" do
      publish(@equipment.sc_key, {"rigged_textured_male.glb" => HOLO, "rigged_textured_female.glb" => HOLO})

      perform

      assert @equipment.holo_rigged_textured_male.attached?
      assert @equipment.holo_rigged_textured_female.attached?
    end

    test "takes in the helpers an item is hung by" do
      helpers = {"attach_offset_left_01" => {"position" => [0.01, 0.02, -0.15], "rotation" => [0, 0, 0.7071, 0.7071]}}
      publish(@equipment.sc_key, {"attach_points.json" => {helpers:}.to_json})

      perform

      assert_equal helpers, @equipment.attach_points
    end

    test "leaves the helpers alone when the file is malformed" do
      publish(@equipment.sc_key, {"attach_points.json" => {helpers: {"attach_offset_left_01" => {"position" => [0, 0]}}}.to_json})

      perform

      assert_nil @equipment.attach_points
    end

    test "skips a helper file that is not an object and keeps the item's renders" do
      publish(@equipment.sc_key, {"attach_points.json" => "[]", "top.png" => PNG})

      perform

      assert_nil @equipment.attach_points
      assert @equipment.top_view.attached?
    end

    test "takes in a module's hull holo, its ports and its doors" do
      ports = {"ports" => [{"name" => "hardpoint_tractor_left", "parent" => nil, "position" => [6.25, 2.5, -8.5], "rotation" => [0, 0, 0, 1], "defaultItem" => "rsi_galaxy_cargo_tractor_turret", "hullNode" => "hardpoint_tractor_left"}],
               "cargo_grids" => [{"name" => "hardpoint_cargo_grid_left", "port" => "hardpoint_cargo_grid_left", "parentPort" => nil, "position" => [-10.1, -0.5, 4.5], "rotation" => [0, 0, 0, 1], "size" => [5, 5, 20], "scu" => 256}]}
      doors = {"doors" => [{"id" => "door_close", "kind" => "door", "duration_s" => 10.0, "parts" => []}]}
      publish(@component.sc_key, {"holo.gltf" => HOLO, "holo_hull.gltf" => HOLO, "hardpoints.json" => ports.to_json, "doors.json" => doors.to_json})

      perform

      assert @component.holo.attached?
      assert @component.holo_hull.attached?
      assert_equal ports, @component.hardpoint_transforms
      assert_equal doors, @component.holo_doors
    end

    test "takes in the ports of a part that has no hull holo, as a turret" do
      turret = create(:component, sc_key: "aegs_hammerhead_gs_scitem_turret_rear")
      ports = {"ports" => [{"name" => "turret_left", "parent" => nil, "position" => [0.5, 0.0, 0.2], "rotation" => [0, 0, 0, 1], "defaultItem" => ""}]}
      publish(turret.sc_key, {"holo.gltf" => HOLO, "hardpoints.json" => ports.to_json})

      perform

      turret.reload

      assert turret.holo.attached?
      assert_not turret.holo_hull.attached?
      assert_equal ports, turret.hardpoint_transforms
    end

    test "leaves a hull export alone on equipment, which has no hull" do
      publish(@equipment.sc_key, {"front.png" => PNG, "holo_hull.gltf" => HOLO, "hardpoints.json" => {"ports" => []}.to_json})

      perform

      assert @equipment.front_view.attached?
      assert_equal ["index.json", "files.json", "front.png"], fetched
    end

    test "skips a name for a field an item does not have" do
      publish(@component.sc_key, {"top_colored.png" => PNG, "extended_front.png" => PNG, "front.png" => PNG})

      perform

      assert @component.front_view.attached?
      assert_equal ["index.json", "files.json", "front.png"], fetched
    end

    test "skips an item whose listing has not changed" do
      @component.update!(item_views_digest: "listing-1")
      publish(@component.sc_key, {"top.png" => PNG})

      perform

      assert_not @component.top_view.attached?
    end

    test "a forced run reads an item whose listing has not changed" do
      @component.update!(item_views_digest: "listing-1")
      publish(@component.sc_key, {"top.png" => PNG})

      perform(nil, nil, true)

      assert @component.top_view.attached?
    end

    test "skips a game-file key no item has and carries on" do
      publish("no_such_item", {"top.png" => PNG})
      publish(@component.sc_key, {"top.png" => PNG})

      perform

      assert @component.top_view.attached?
    end

    test "keeps a view uploaded by hand over an imported render" do
      @component.top_view.attach(io: StringIO.new("by hand"), filename: "top.png")
      @component.update!(item_view_md5s: {"top_view" => Digest::MD5.hexdigest(PNG)})
      blob = @component.top_view.blob
      publish(@component.sc_key, {"top.png" => PNG})

      perform

      assert_equal blob, @component.top_view.blob
    end

    test "leaves a render detached in the admin detached on a full run" do
      @component.update!(item_view_md5s: {"top_view" => Digest::MD5.hexdigest(PNG)})
      publish(@component.sc_key, {"top.png" => PNG, "holo_textured.gltf" => HOLO})

      perform

      assert_not @component.top_view.attached?
      assert @component.holo_textured.attached?
    end

    test "restores a detached render when the item is synced" do
      @component.update!(item_view_md5s: {"top_view" => Digest::MD5.hexdigest(PNG)})
      publish(@component.sc_key, {"top.png" => PNG})

      perform("Component", @component.id)

      assert @component.top_view.attached?
    end

    test "syncs one item even when its listing has not changed" do
      @equipment.update!(item_views_digest: "listing-1")
      publish(@equipment.sc_key, {"top.png" => PNG})

      perform("Equipment", @equipment.id)

      assert @equipment.top_view.attached?
    end

    test "syncs only the given item" do
      publish(@component.sc_key, {"top.png" => PNG})
      publish(@equipment.sc_key, {"top.png" => PNG})

      perform("Equipment", @equipment.id)

      assert @equipment.top_view.attached?
      assert_not @component.top_view.attached?
    end

    test "syncs nothing for a record type that is not an item" do
      publish(@component.sc_key, {"top.png" => PNG})

      perform("Model", @component.id)

      assert_not @component.top_view.attached?
    end

    test "skips an item two folders claim" do
      publish(@component.sc_key, {"top.png" => PNG})
      @index["other-folder"] = @index[@component.sc_key].merge(scKey: @component.sc_key)
      @objects["index.json"] = {items: @index}.to_json

      perform

      assert_not @component.top_view.attached?
    end

    test "skips a game-file key both a component and equipment carry" do
      shared = create(:equipment, sc_key: "shared_key")
      component = create(:component, sc_key: "shared_key")
      publish("shared_key", {"top.png" => PNG})

      perform

      assert_not shared.reload.top_view.attached?
      assert_not component.reload.top_view.attached?
    end

    test "fetches only the given item's listing for a single sync" do
      publish(@component.sc_key, {"top.png" => PNG})
      publish(@equipment.sc_key, {"top.png" => PNG})

      perform("Equipment", @equipment.id)

      assert_equal ["index.json", "files.json", "top.png"], fetched
    end

    test "does nothing without a bucket" do
      ::ScData::ItemViewsStore.stubs(:configured?).returns(false)
      ::ScData::ItemViewsStore.expects(:new).never

      perform
    end
  end
end
