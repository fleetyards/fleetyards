# frozen_string_literal: true

require "test_helper"
require "support/hangar_import_fixtures"
require "support/modular_hull_helper"

class HangarSyncTest < ActiveSupport::TestCase
  include HangarImportFixtures

  setup do
    load_loader_fixtures
    @user = create(:user)
    @input = JSON.parse(Rails.root.join("test/fixtures/sync/rsi_hangar.json").read)
  end

  class WithExistingVehiclesTest < HangarSyncTest
    setup do
      @andromeda_model = Model.find_by!(slug: "rsi-constellation-andromeda")
      @corsair_model = Model.find_by!(slug: "drak-corsair")
      @javelin_model = Model.find_by!(slug: "aegs-javelin")

      @andromeda_ship = create(:vehicle, user: @user, model: @andromeda_model, name: "USS Troi", wanted: false, public: true)
      @pirate_ship = create(:vehicle, user: @user, model: @corsair_model, wanted: false)
      @jav_ship = create(:vehicle, user: @user, model: @javelin_model, wanted: false, public: true, flagship: true)
    end

    test "syncs all data" do
      travel_to 1.minute.from_now do
        result = ::HangarSync.new(@input).run(@user.id)

        assert_equal [@andromeda_ship.id, @pirate_ship.id].sort, result[:found_vehicles].sort
        assert_equal [@jav_ship.id], result[:moved_vehicles_to_wanted]
        assert_equal 47, result[:imported_vehicles].size
        assert_equal [], result[:missing_components]
        assert_equal [], result[:missing_models]
        assert_equal [], result[:imported_components]
        assert_equal [], result[:found_components]
        assert_equal [], result[:missing_component_vehicles]
        assert_equal [], result[:imported_upgrades]
        assert_equal [], result[:found_upgrades]

        assert_equal "USS Troi", @andromeda_ship.reload.name
        assert_equal "Enterprise", @pirate_ship.reload.name
      end
    end

    test "keeps matching a ship its owner hid, and leaves it hidden" do
      @andromeda_ship.update!(hidden_by_user: true)

      travel_to 1.minute.from_now do
        result = ::HangarSync.new(@input).run(@user.id)

        assert_includes result[:found_vehicles], @andromeda_ship.id
        assert_equal 47, result[:imported_vehicles].size
      end

      @andromeda_ship.reload
      assert @andromeda_ship.hidden_by_user
      assert_not_nil @andromeda_ship.rsi_pledge_id
      assert_equal 1, @user.vehicles.where(model: @andromeda_model, loaner: false).count
    end

    # The sync renames the corsair and moves the javelin to wanted -- both
    # columns a user edits by hand, so nothing about the row says which of the
    # two wrote it. It is held out at the entry point instead.
    test "records no versions, though it writes columns a user's edit would" do
      travel_to 1.minute.from_now do
        assert_no_difference -> { PaperTrail::Version.where(item_type: "Vehicle").count } do
          ::HangarSync.new(@input).run(@user.id)
        end
      end

      assert_equal "Enterprise", @pirate_ship.reload.name
      assert @jav_ship.reload.wanted
    end

    test "finishes an import a stopped worker had already started" do
      import = ::Imports::HangarSync.create!(user_id: @user.id, input: @input)
      import.start!

      ::HangarSync.new(@input).run_with_import(import)

      assert_predicate import.reload, :finished?
    end

    test "files every vehicle it touched into the target group" do
      group = HangarGroup.create!(user_id: @user.id, name: "RSI", color: "#ffffff")
      import = ::Imports::HangarSync.create!(user_id: @user.id, input: @input, hangar_group_id: group.id)

      ::HangarSync.new(@input).run_with_import(import)

      # Matched and newly created alike -- an RSI hangar carries no group
      # information, so filing only the new ones would leave the list split.
      assert_includes group.reload.vehicles.pluck(:id), @andromeda_ship.id
      assert_predicate group.vehicles.count, :positive?
    end

    test "does not stack a duplicate task force on a re-sync" do
      group = HangarGroup.create!(user_id: @user.id, name: "RSI", color: "#ffffff")

      2.times do
        import = ::Imports::HangarSync.create!(user_id: @user.id, input: @input, hangar_group_id: group.id)
        ::HangarSync.new(@input).run_with_import(import)
      end

      counts = TaskForce.where(hangar_group_id: group.id).group(:vehicle_id).count

      assert_equal [1], counts.values.uniq
    end

    test "a cancelled sync leaves unreached vehicles alone" do
      import = ::Imports::HangarSync.create!(user_id: @user.id, input: @input)

      sync = ::HangarSync.new(@input)
      # Stop on the first checkpoint, with the state already moved the way
      # `request_cancel!` moves it -- so the run breaks out mid-list rather
      # than refusing to start.
      sync.define_singleton_method(:stop_requested?) do |index|
        next false unless index.zero?

        import.request_cancel!
        @cancelled = true
      end

      sync.run_with_import(import)

      # The run never saw the rest of the pledge list, so nothing it had not
      # reached may be treated as unmatched and pushed onto the wishlist.
      refute_predicate @jav_ship.reload, :wanted?
      refute_predicate @andromeda_ship.reload, :wanted?
      assert_predicate import.reload, :cancelled?
    end
  end

  # The javelin is the one existing ship the pledge list does not carry, so it
  # is what every action below is about. The andromeda is one it does carry: a
  # run that recognises none of the user's ships acts on nothing.
  class UnmatchedVehiclesTest < HangarSyncTest
    setup do
      @javelin_model = Model.find_by!(slug: "aegs-javelin")
      @jav_ship = create(:vehicle, user: @user, model: @javelin_model, name: "Ozymandias", wanted: false)
      create(:vehicle, user: @user, model: Model.find_by!(slug: "rsi-constellation-andromeda"), wanted: false)
    end

    def run_with(**attributes)
      import = ::Imports::HangarSync.create!(user_id: @user.id, input: @input, **attributes)

      ::HangarSync.new(@input).run_with_import(import)
    end

    test "moves what it did not find to the wishlist by default" do
      result = run_with

      assert_equal [@jav_ship.id], result[:moved_vehicles_to_wanted]
      assert_equal [], result[:deleted_vehicles]
      assert_predicate @jav_ship.reload, :wanted?
    end

    test "deletes what it did not find, and names it" do
      result = run_with(unmatched_vehicles_action: "delete")

      assert_equal ["Ozymandias"], result[:deleted_vehicles]
      assert_equal [], result[:moved_vehicles_to_wanted]
      refute Vehicle.exists?(@jav_ship.id)
    end

    # What a changed RSI page sends once only components and paints parse.
    test "deletes nothing from a pledge list without a single ship" do
      input = @input.reject { |item| item["type"] == "ship" }
      import = ::Imports::HangarSync.create!(user_id: @user.id, input:, unmatched_vehicles_action: "delete")

      result = ::HangarSync.new(input).run_with_import(import)

      assert Vehicle.exists?(@jav_ship.id)
      refute_predicate @jav_ship.reload, :wanted?
      assert_equal [], result[:deleted_vehicles]
      assert_includes result[:unchanged_vehicles], @jav_ship.id
    end

    test "leaves what it did not find alone when the parser could not read every item" do
      unread = {unread_pages: [{check: "missing_kinds", page_number: 3, details: ["item without kind"]}]}.to_json
      import = ::Imports::HangarSync.create!(user_id: @user.id, input: @input, unmatched_vehicles_action: "delete", import_data: unread)

      result = ::HangarSync.new(@input).run_with_import(import)

      assert Vehicle.exists?(@jav_ship.id)
      assert_equal [], result[:deleted_vehicles]
      assert_equal [@jav_ship.id], result[:unchanged_vehicles]
      assert result[:incomplete]
      assert import.reload.finished?
      assert_includes Notification.where(user: @user, notification_type: "hangar_sync_finished").sole.body,
        I18n.t("notifications.hangar_sync_finished.incomplete")
    end

    test "says nothing about unread items after a sync that read every one" do
      result = run_with(unmatched_vehicles_action: "delete")

      assert_nil result[:incomplete]
    end

    # Ships the user added by hand and RSI lists only new models: the run
    # matched none of them, but it did recognise ships, so the choice applies.
    test "acts on what it did not find when it only imported new ships" do
      user = create(:user)
      javelin = create(:vehicle, user:, model: @javelin_model, name: "Ozymandias", wanted: false)
      import = ::Imports::HangarSync.create!(user_id: user.id, input: @input, unmatched_vehicles_action: "delete")

      result = ::HangarSync.new(@input).run_with_import(import)

      refute Vehicle.exists?(javelin.id)
      assert_equal ["Ozymandias"], result[:deleted_vehicles]
    end

    test "takes what hangs off a deleted vehicle with it" do
      task_force = TaskForce.create!(
        vehicle: @jav_ship,
        hangar_group: HangarGroup.create!(user_id: @user.id, name: "Capitals", color: "#ffffff")
      )

      run_with(unmatched_vehicles_action: "delete")

      refute TaskForce.exists?(task_force.id)
    end

    test "leaves what it did not find alone, and still reports it" do
      result = run_with(unmatched_vehicles_action: "keep")

      assert_equal [@jav_ship.id], result[:unchanged_vehicles]
      assert_equal [], result[:moved_vehicles_to_wanted]

      @jav_ship.reload
      refute_predicate @jav_ship, :wanted?
      assert_equal "Ozymandias", @jav_ship.name
    end

    test "files what it did not find into its own group, without touching the ship" do
      group = HangarGroup.create!(user_id: @user.id, name: "Sort me out", color: "#ffffff")

      result = run_with(unmatched_vehicles_action: "group", unmatched_hangar_group_id: group.id)

      assert_equal [@jav_ship.id], result[:grouped_vehicles]
      assert_equal [@jav_ship.id], group.reload.vehicles.pluck(:id)
      refute_predicate @jav_ship.reload, :wanted?
    end

    # The rows are inserted in bulk, so no callback queues the fleet update.
    test "refreshes the fleet entry of a vehicle it files into a group" do
      group = HangarGroup.create!(user_id: @user.id, name: "Sort me out", color: "#ffffff")
      Updater::FleetVehicleUpdateJob.jobs.clear

      run_with(unmatched_vehicles_action: "group", unmatched_hangar_group_id: group.id)

      assert_includes Updater::FleetVehicleUpdateJob.jobs.map { |job| job["args"].first }, @jav_ship.id
    end

    test "does not stack a task force when the same run is repeated" do
      group = HangarGroup.create!(user_id: @user.id, name: "Sort me out", color: "#ffffff")

      2.times { run_with(unmatched_vehicles_action: "group", unmatched_hangar_group_id: group.id) }

      assert_equal 1, TaskForce.where(hangar_group_id: group.id, vehicle_id: @jav_ship.id).count
    end

    # A wishlisted ship is one the user does not own, so it is absent from every
    # RSI hangar and unmatched on every single run. Under `delete` that would
    # empty the whole wishlist on the first sync.
    test "never reaches a ship that is already on the wishlist" do
      wishlisted = create(:vehicle, user: @user, model: Model.find_by!(slug: "aegs-idris-p"), wanted: true)

      result = run_with(unmatched_vehicles_action: "delete")

      assert Vehicle.exists?(wishlisted.id)
      refute_includes result[:deleted_vehicles], wishlisted.name
    end

    # The group can go between queueing a sync and running one -- the foreign key
    # nullifies rather than cascading. The run has to stay harmless and the
    # import has to still finish, rather than sticking in a state that blocks
    # every later sync.
    test "leaves them alone when the group has gone since the run was queued" do
      group = HangarGroup.create!(user_id: @user.id, name: "Sort me out", color: "#ffffff")
      import = ::Imports::HangarSync.create!(
        user_id: @user.id, input: @input,
        unmatched_vehicles_action: "group", unmatched_hangar_group_id: group.id
      )

      group.destroy!

      assert_nil import.reload.unmatched_hangar_group_id

      result = ::HangarSync.new(@input).run_with_import(import)

      assert_equal [@jav_ship.id], result[:unchanged_vehicles]
      assert_equal [], result[:grouped_vehicles]
      refute_predicate @jav_ship.reload, :wanted?
      assert_predicate import.reload, :finished?
    end

    # Stopping a sync is how a user gets out of a scrape that came back short.
    # Under `delete` an unreached vehicle is not recoverable, so the guard that
    # already covered the wishlist move has to cover this too.
    test "a cancelled run deletes nothing" do
      import = ::Imports::HangarSync.create!(user_id: @user.id, input: @input, unmatched_vehicles_action: "delete")

      sync = ::HangarSync.new(@input)
      sync.define_singleton_method(:stop_requested?) do |index|
        next false unless index.zero?

        import.request_cancel!
        @cancelled = true
      end

      sync.run_with_import(import)

      assert Vehicle.exists?(@jav_ship.id)
    end

    # `@cancelled` is only set at the ship loop's checkpoints, so a cancel that
    # lands after the last one leaves it false while the row already says
    # cancelled. Simulated by cancelling from the call immediately before
    # reconciliation, which is the one window no checkpoint covers.
    test "a cancel landing after the last checkpoint still deletes nothing" do
      import = ::Imports::HangarSync.create!(user_id: @user.id, input: @input, unmatched_vehicles_action: "delete")

      sync = ::HangarSync.new(@input)
      sync.define_singleton_method(:assign_target_group) do |vehicle_ids|
        import.request_cancel!

        super(vehicle_ids)
      end

      sync.run_with_import(import)

      assert Vehicle.exists?(@jav_ship.id)
    end
  end

  class WithBundledSnubCraftsTest < HangarSyncTest
    setup do
      @andromeda_model = Model.find_by!(slug: "rsi-constellation-andromeda")
      @snub_model = Model.find_by!(slug: "drak-corsair")
      @andromeda_model.snub_crafts << @snub_model
    end

    test "auto-creates bundled child vehicles for synced ships" do
      result = ::HangarSync.new(@input).run(@user.id)

      andromeda_vehicle = Vehicle.find(result[:imported_vehicles]).find { |v| v.model_id == @andromeda_model.id }
      assert andromeda_vehicle.present?

      bundled = Vehicle.where(bundled: true, vehicle_id: andromeda_vehicle.id, user_id: @user.id)
      assert_equal 1, bundled.count
      assert_equal @snub_model.id, bundled.first.model_id
    end

    test "does not move bundled children to wanted during reconciliation" do
      andromeda_vehicle = create(:vehicle, user: @user, model: @andromeda_model, wanted: false)
      bundled = Vehicle.find_by(bundled: true, vehicle_id: andromeda_vehicle.id)
      assert bundled.present?

      ::HangarSync.new(@input).run(@user.id)

      assert_equal true, bundled.reload.bundled
      assert_equal false, bundled.wanted
    end

    test "creates no bundled child vehicles when the run opted out" do
      import = ::Imports::HangarSync.create!(user_id: @user.id, input: @input, add_bundled_vehicles: false)

      ::HangarSync.new(@input).run_with_import(import)

      assert_empty Vehicle.where(bundled: true, user_id: @user.id)
    end

    # The option prevents new rows; it does not orphan the ones the user already
    # has. A parent the sync pushes onto the wishlist still takes its snub craft
    # with it, or the two would disagree about whether the ship is owned.
    test "keeps an existing bundled child following its parent when opted out" do
      javelin_model = Model.find_by!(slug: "aegs-javelin")
      javelin_model.snub_crafts << @snub_model

      # Absent from the pledge list, so the sync pushes it onto the wishlist --
      # and the snub craft it carries has to go with it, or the two disagree
      # about whether the ship is owned.
      javelin = create(:vehicle, user: @user, model: javelin_model, wanted: false)
      bundled = Vehicle.find_by!(bundled: true, vehicle_id: javelin.id)
      # One the pledge list carries, so the run recognises the hangar at all.
      create(:vehicle, user: @user, model: @andromeda_model, wanted: false)
      refute_predicate bundled, :wanted?

      import = ::Imports::HangarSync.create!(user_id: @user.id, input: @input, add_bundled_vehicles: false)
      ::HangarSync.new(@input).run_with_import(import)

      assert_predicate javelin.reload, :wanted?
      assert_predicate bundled.reload, :wanted?
    end

    test "restores the switch once the run is over" do
      import = ::Imports::HangarSync.create!(user_id: @user.id, input: @input, add_bundled_vehicles: false)

      ::HangarSync.new(@input).run_with_import(import)

      refute Vehicle.skip_bundled_snub_crafts

      other_user = create(:user)
      create(:vehicle, user: other_user, model: @andromeda_model, wanted: false)

      assert_predicate Vehicle.where(bundled: true, user_id: other_user.id).count, :positive?
    end
  end

  class WhenRsiPledgeIdChangesTest < HangarSyncTest
    setup do
      @andromeda_model = Model.find_by!(slug: "rsi-constellation-andromeda")
      @andromeda_ship = create(:vehicle, user: @user, model: @andromeda_model, name: "USS Troi", wanted: false, public: true,
        rsi_pledge_id: "OLD_PLEDGE_ID", rsi_pledge_synced_at: 1.day.ago)
    end

    test "updates the existing vehicle instead of creating a duplicate" do
      travel_to 1.minute.from_now do
        result = ::HangarSync.new(@input).run(@user.id)

        assert_includes result[:found_vehicles], @andromeda_ship.id
        refute_includes result[:moved_vehicles_to_wanted], @andromeda_ship.id

        @andromeda_ship.reload
        assert_equal "00064313", @andromeda_ship.rsi_pledge_id
        assert_equal false, @andromeda_ship.wanted
        assert_equal "USS Troi", @andromeda_ship.name

        andromeda_vehicles = Vehicle.where(user_id: @user.id, model_id: @andromeda_model.id)
        assert_equal 1, andromeda_vehicles.count
      end
    end
  end

  class WithPaintOnlyPledgeTest < HangarSyncTest
    test "matches a paint the RSI hangar names after its ship" do
      gladius = Model.find_by!(slug: "aegs-gladius")
      paint = create(:model_paint, :with_store_image, model: gladius, name: "Dunlevy")

      input = @input + [{"id" => "99999", "type" => "ship", "name" => "Gladius Dunlevy"}]

      result = ::HangarSync.new(input).run(@user.id)

      assert_equal [], result[:missing_models]

      vehicle = Vehicle.where(id: result[:imported_vehicles]).joins(:vehicle_paints)
        .find_by(vehicle_paints: {model_paint_id: paint.id})
      assert vehicle.present?
      assert_equal gladius.id, vehicle.model_id
      assert_equal "99999", vehicle.vehicle_paints.sole.rsi_pledge_id
      assert_equal paint, vehicle.picture
    end

    test "records the paint of a painted pledge on the hull that owns it" do
      gladius = Model.find_by!(slug: "aegs-gladius")
      paint = create(:model_paint, model: gladius, name: "Dunlevy")
      existing = create(:vehicle, user: @user, model: gladius, bought_via: :pledge_store, model_paint_ids: [paint.id])

      ::HangarSync.new([{"id" => "99999", "type" => "ship", "name" => "Gladius Dunlevy"}]).run(@user.id)

      assert_equal "99999", existing.reload.vehicle_paints.sole.rsi_pledge_id
      assert_equal 1, Vehicle.where(user: @user, model: gladius).count
    end

    test "matches a paint pledge RSI renamed along with its ship" do
      paint = ModelPaint.find_by!(slug: "constellation-phoenix-emerald")
      existing = create(:vehicle, user: @user, model: paint.model, bought_via: :pledge_store, model_paint_ids: [paint.id])

      result = ::HangarSync.new([
        {"id" => "99999", "type" => "ship", "name" => "Constellation Mk IV Phoenix Emerald"},
        {"id" => "11111", "type" => "ship", "name" => "Gladius"}
      ]).run(@user.id)

      assert_empty result[:missing_models]
      assert_not existing.reload.wanted
      assert_equal "99999", existing.vehicle_paints.sole.rsi_pledge_id
    end

    %w[Carbon Talus].product(["Argo Mole - %s Edition", "MOLE - %s Edition"]).each do |edition, format|
      name = format % edition

      test "matches #{name} to the MOLE's own #{edition} paint" do
        paint = ModelPaint.find_by!(rsi_name: "Argo Mole #{edition} Edition")
        create(:model_paint, model: Model.where.not(id: paint.model_id).first!, name: edition)
        paint.update!(name: edition)

        result = ::HangarSync.new([{"id" => "99999", "type" => "ship", "name" => name}]).run(@user.id)

        assert_empty result[:missing_models]
        vehicle = Vehicle.find_by!(user: @user)
        assert_equal paint.model_id, vehicle.model_id
        assert_equal [paint.id], vehicle.model_paint_ids
      end
    end

    test "records the paint of a pledge named after its hull and paint" do
      paint = ModelPaint.find_by!(rsi_name: "Mustang Alpha Vindicator")

      result = ::HangarSync.new([{"id" => "99999", "type" => "ship", "name" => "Mustang Alpha Vindicator"}]).run(@user.id)

      assert_empty result[:missing_models]
      assert_equal [paint.id], Vehicle.find_by!(user: @user).model_paint_ids
    end

    test "matches the G12a RSI's hangar lists as Rover" do
      result = ::HangarSync.new([{"id" => "99999", "type" => "ship", "name" => "Rover"}]).run(@user.id)

      assert_empty result[:missing_models]
      assert_equal "G12a", Vehicle.find_by!(user: @user).model.name
    end

    test "keeps a pledge its owner relabelled instead of creating it again" do
      gladius = Model.find_by!(slug: "aegs-gladius")
      relabelled = create(:vehicle, user: @user, model: gladius, bought_via: :reward_or_loot, rsi_pledge_id: "11111")

      ::HangarSync.new([{"id" => "11111", "type" => "ship", "name" => "Gladius"}]).run(@user.id)

      assert_predicate relabelled.reload, :bought_via_reward_or_loot?
      assert_equal 1, Vehicle.where(user: @user, model: gladius).count
    end

    test "leaves a looted ship with no pledge out of the sync" do
      gladius = Model.find_by!(slug: "aegs-gladius")
      looted = create(:vehicle, user: @user, model: gladius, bought_via: :reward_or_loot)

      ::HangarSync.new([{"id" => "11111", "type" => "ship", "name" => "Gladius"}]).run(@user.id)

      assert_nil looted.reload.rsi_pledge_id
      assert_equal 2, Vehicle.where(user: @user, model: gladius).count
    end

    test "leaves a plain pledge's hull to it when a painted pledge comes first" do
      gladius = Model.find_by!(slug: "aegs-gladius")
      create(:model_paint, model: gladius, name: "Dunlevy")
      plain = create(:vehicle, user: @user, model: gladius, bought_via: :pledge_store, rsi_pledge_id: "11111")

      ::HangarSync.new([
        {"id" => "99999", "type" => "ship", "name" => "Gladius Dunlevy"},
        {"id" => "11111", "type" => "ship", "name" => "Gladius"}
      ]).run(@user.id)

      assert_equal "11111", plain.reload.rsi_pledge_id
      assert_empty plain.model_paint_ids
      assert_equal 2, Vehicle.where(user: @user, model: gladius).count
    end
  end

  class NotificationTest < HangarSyncTest
    test "summarises the sync in the notification body" do
      result = ::HangarSync.new(@input).run(@user.id)

      body = Notification.find_by!(user: @user, notification_type: :hangar_sync_finished).body

      assert_includes body, I18n.t("notifications.hangar_sync_finished.body")
      assert_includes body, "- Added ships: **#{result[:imported_vehicles].size}**"
      refute_includes body, "Found ships"
      refute_includes body, I18n.t("notifications.hangar_sync_finished.warnings")
    end

    test "lists the items a sync could not match" do
      input = @input + [{"id" => "1", "type" => "ship", "name" => "Mystery Ship"}]

      ::HangarSync.new(input).run(@user.id)

      body = Notification.find_by!(user: @user, notification_type: :hangar_sync_finished).body

      assert_includes body, I18n.t("notifications.hangar_sync_finished.warnings")
      assert_includes body, "- Ships not found: **1** (Mystery Ship)"
    end

    test "caps the listed items and counts the rest" do
      missing = (1..12).map { |index| {"id" => index.to_s, "type" => "ship", "name" => "Mystery Ship #{index}"} }

      ::HangarSync.new(@input + missing).run(@user.id)

      body = Notification.find_by!(user: @user, notification_type: :hangar_sync_finished).body

      assert_includes body, "Mystery Ship 10"
      refute_includes body, "Mystery Ship 11"
      assert_includes body, I18n.t("notifications.hangar_sync_finished.more_items", count: 2)
    end
  end

  class PledgeItemsTest < HangarSyncTest
    setup do
      @input += [
        {"id" => "00064530", "name" => "Poster - Banu Merchantman", "type" => "flair"},
        {"id" => "00064530", "name" => "Poster - Banu Merchantman", "type" => "flair"},
        {"id" => "00064531", "name" => "Space Globe - Terra", "type" => "flair", "image" => "https://media.test/globe.jpg",
         "pledgeName" => "Space Globe - Terra", "pledgeValue" => 15.0, "pledgeItemCount" => 1,
         "pledgeCreatedOn" => "2026-09-30", "meltable" => true},
        {"id" => "00064532", "name" => "CSV - Granite Paint", "type" => "skin",
         "pledgeName" => "Standalone Ships - CSV-SM plus Granite Paint", "pledgeValue" => 1240.5, "pledgeItemCount" => 3}
      ]
    end

    test "stores the paints and the hangar flair" do
      ::HangarSync.new(@input).run(@user.id)

      skins = @input.select { |item| item["type"] == "skin" }
      assert_equal skins.map { |item| [item["id"], item["name"]] }.uniq.size, @user.hangar_pledge_items.paints.count
      assert @user.hangar_pledge_items.paints.exists?(rsi_pledge_id: "00064529", name: "Hurricane - Waylay Camo Paint")

      poster = @user.hangar_pledge_items.flair.find_by!(name: "Poster - Banu Merchantman")
      assert_equal 2, poster.quantity
      assert_equal "https://media.test/globe.jpg", @user.hangar_pledge_items.flair.find_by!(name: "Space Globe - Terra").image_url
    end

    test "keeps the pledge's melt value, and gives an item its own only when it is the whole pledge" do
      ::HangarSync.new(@input).run(@user.id)

      globe = @user.hangar_pledge_items.flair.find_by!(name: "Space Globe - Terra")
      assert_equal 15, globe.melt_value
      assert globe.meltable
      assert_equal Date.new(2026, 9, 30), globe.pledge_created_on

      paint = @user.hangar_pledge_items.paints.find_by!(name: "CSV - Granite Paint")
      assert_nil paint.melt_value
      assert_not paint.meltable
      assert_equal BigDecimal("1240.5"), paint.pledge_value
      assert_equal "Standalone Ships - CSV-SM plus Granite Paint", paint.pledge_name
    end

    test "reports the paints and flair it stored, in the result and the notification" do
      result = ::HangarSync.new(@input).run(@user.id)

      assert_equal @user.hangar_pledge_items.paints.pluck(:id).sort, result[:synced_paints].sort
      assert_equal @user.hangar_pledge_items.flair.pluck(:id).sort, result[:synced_hangar_flair].sort

      body = Notification.find_by!(user: @user, notification_type: :hangar_sync_finished).body
      assert_includes body, "- Paints synced: **#{result[:synced_paints].size}**"
      assert_includes body, "- Hangar flair synced: **2**"
    end

    test "reports no flair when the run does not sync it" do
      import = ::Imports::HangarSync.create!(user_id: @user.id, input: @input, sync_hangar_flair: false)
      result = ::HangarSync.new(@input).run_with_import(import)

      assert_empty result[:synced_hangar_flair]
      assert_predicate result[:synced_paints], :any?
    end

    test "replaces what the last sync stored, and keeps when an item was first seen" do
      ::HangarSync.new(@input).run(@user.id)
      first_seen = @user.hangar_pledge_items.flair.find_by!(name: "Space Globe - Terra").created_at

      travel_to 1.day.from_now do
        ::HangarSync.new(@input.reject { |item| item["name"] == "Poster - Banu Merchantman" }).run(@user.id)
      end

      assert_not @user.hangar_pledge_items.exists?(name: "Poster - Banu Merchantman")
      assert_equal first_seen, @user.hangar_pledge_items.flair.find_by!(name: "Space Globe - Terra").created_at
    end

    test "keeps paints and flair it did not see when the parser could not read every item" do
      ::HangarSync.new(@input).run(@user.id)
      stored_ids = @user.hangar_pledge_items.pluck(:id).sort

      without_paints = @input.reject { |item| item["type"] == "skin" || item["name"] == "Space Globe - Terra" }
      unread = {unread_pages: [{check: "unknown_kinds", page_number: 1, details: ['unknown kind "Livery"']}]}.to_json
      import = ::Imports::HangarSync.create!(user_id: @user.id, input: without_paints, import_data: unread)
      ::HangarSync.new(without_paints).run_with_import(import)

      assert_equal stored_ids, @user.hangar_pledge_items.pluck(:id).sort
    end

    test "leaves the stored paints alone when the run does not sync them" do
      ::HangarSync.new(@input).run(@user.id)
      paint_ids = @user.hangar_pledge_items.paints.pluck(:id).sort

      without_paints = @input.reject { |item| item["type"] == "skin" || item["name"] == "Space Globe - Terra" }
      import = ::Imports::HangarSync.create!(user_id: @user.id, input: without_paints, sync_paints: false)
      ::HangarSync.new(without_paints).run_with_import(import)

      assert_equal paint_ids, @user.hangar_pledge_items.paints.pluck(:id).sort
      assert_not @user.hangar_pledge_items.flair.exists?(name: "Space Globe - Terra")
    end

    test "leaves the stored flair alone when the run does not sync it" do
      ::HangarSync.new(@input).run(@user.id)

      ships = @input.select { |item| item["type"] == "ship" }
      import = ::Imports::HangarSync.create!(user_id: @user.id, input: ships, sync_hangar_flair: false)
      ::HangarSync.new(ships).run_with_import(import)

      assert_empty @user.hangar_pledge_items.paints
      assert @user.hangar_pledge_items.flair.exists?(name: "Space Globe - Terra")
    end

    test "stores FPS equipment, and sorts the items RSI lists without a kind or as the wrong one" do
      create(:equipment, name: "Arrowhead \"Pathfinder\" Sniper Rifle")
      create(:equipment, name: "Njakte Knife")
      create(:equipment, name: "Tailwind Flight Helmet Drake")
      create(:equipment, name: "Skullcap Helmet")
      create(:equipment, name: "Poster")
      input = @input + [
        {"id" => "00064540", "name" => "Klaus & Werner Arrowhead 'Pathfinder' Snipe...", "type" => "equipment"},
        {"id" => "00064540", "name" => "Enjakte Knife", "type" => "equipment"},
        {"id" => "00064540", "name" => "Enjakte Kni...", "type" => "equipment"},
        {"id" => "00064541", "name" => "RSI Constellation Mk V Coin", "type" => "equipment"},
        {"id" => "00064541", "name" => "Luminalia Mug", "type" => "equipment"},
        {"id" => "00064541", "name" => "Tailwind ‘Drake’ Helmet", "type" => "extra"},
        {"id" => "00064541", "name" => "Doomsday Skullcap Helmet", "type" => "extra"},
        {"id" => "00064541", "name" => "600i Explorer - 2953 Best In Show Poster", "type" => "extra"},
        {"id" => "00064541", "name" => "Self-Land Hangar", "type" => "extra"},
        {"id" => "00064541", "name" => "Galaxy - Starwalker Paint", "type" => "extra"}
      ]

      result = ::HangarSync.new(input).run(@user.id)

      assert_equal ["Doomsday Skullcap Helmet", "Enjakte Kni...", "Enjakte Knife", "Klaus & Werner Arrowhead 'Pathfinder' Snipe...",
        "Tailwind ‘Drake’ Helmet"],
        @user.hangar_pledge_items.equipment.order(:name).pluck(:name)
      assert_equal ["600i Explorer - 2953 Best In Show Poster", "Luminalia Mug", "RSI Constellation Mk V Coin",
        "Self-Land Hangar"],
        @user.hangar_pledge_items.flair.where(rsi_pledge_id: "00064541").order(:name).pluck(:name)
      assert_equal ["Galaxy - Starwalker Paint"],
        @user.hangar_pledge_items.paints.where(rsi_pledge_id: "00064541").pluck(:name)
      assert_equal @user.hangar_pledge_items.equipment.pluck(:id).sort, result[:synced_equipment].sort

      body = Notification.find_by!(user: @user, notification_type: :hangar_sync_finished).body
      assert_includes body, "- FPS equipment synced: **5**"
    end

    test "matches gear RSI names differently from the game" do
      create(:equipment, name: "The Hill Horror Helmet")
      create(:equipment, name: "Second Tevarin War Service Trousers")
      input = @input + [
        {"id" => "00064541", "name" => "Scarecrow Helmet", "type" => "equipment"},
        {"id" => "00064541", "name" => "Navy Surplus Second Tevarin War Service Pants", "type" => "equipment"}
      ]

      ::HangarSync.new(input).run(@user.id)

      assert_equal ["Navy Surplus Second Tevarin War Service Pants", "Scarecrow Helmet"],
        @user.hangar_pledge_items.equipment.order(:name).pluck(:name)
    end

    test "sorts the catalogue only once a run" do
      input = @input + [{"id" => "00064541", "name" => "Self-Land Hangar", "type" => "extra"}]

      catalogue = ::HangarPledgeItems::Sync::EquipmentCatalogue.new
      ::HangarPledgeItems::Sync::EquipmentCatalogue.expects(:new).once.returns(catalogue)

      ::HangarSync.new(input).run(@user.id)
    end

    test "leaves the stored equipment alone when the run does not sync it" do
      create(:equipment, name: "Arrowhead Sniper Rifle")
      input = @input + [{"id" => "00064540", "name" => "Arrowhead Sniper Rifle", "type" => "equipment"}]
      ::HangarSync.new(input).run(@user.id)

      import = ::Imports::HangarSync.create!(user_id: @user.id, input: @input, sync_equipment: false)
      result = ::HangarSync.new(@input).run_with_import(import)

      assert_empty result[:synced_equipment]
      assert @user.hangar_pledge_items.equipment.exists?(name: "Arrowhead Sniper Rifle")
    end

    test "a cancelled run leaves the stored paints and flair alone" do
      ::HangarSync.new(@input).run(@user.id)
      import = ::Imports::HangarSync.create!(user_id: @user.id, input: [])
      import.request_cancel!

      sync = ::HangarSync.new([])
      sync.instance_variable_set(:@import, import)
      sync.send(:sync_pledge_items, @user)

      assert @user.hangar_pledge_items.flair.exists?(name: "Space Globe - Terra")
    end
  end

  class ModulesTest < HangarSyncTest
    test "adds a Galaxy module to the Galaxy it belongs to" do
      galaxy = Model.find_by!(slug: "rsi-galaxy")
      cargo = create(:model_module, name: "Cargo Module")
      create(:module_hardpoint, model: galaxy, model_module: cargo)
      vehicle = create(:vehicle, user: @user, model: galaxy, wanted: false)

      result = ::HangarSync.new([
        {"id" => "00012345", "name" => "Galaxy - Cargo Module", "type" => "component"}
      ]).run(@user.id)

      assert_equal 1, result[:imported_components].size
      assert_equal cargo.id, vehicle.vehicle_modules.sole.model_module_id
      assert_equal ["Galaxy - Cargo Module"], @user.hangar_pledge_items.ship_components.pluck(:name)
      # Counted once, with the modules.
      assert_empty result[:synced_ship_components]
    end

    test "keeps a module whose ship is not in the hangar without a warning" do
      galaxy = Model.find_by!(slug: "rsi-galaxy")
      cargo = create(:model_module, name: "Cargo Module")
      create(:module_hardpoint, model: galaxy, model_module: cargo)

      result = ::HangarSync.new([
        {"id" => "00012349", "name" => "Galaxy - Cargo Module", "type" => "component"}
      ]).run(@user.id)

      assert_empty result[:missing_component_vehicles]
      assert_equal ["Galaxy - Cargo Module"], @user.hangar_pledge_items.ship_components.pluck(:name)
    end

    test "warns about a module without its ship when ship components are not synced" do
      galaxy = Model.find_by!(slug: "rsi-galaxy")
      cargo = create(:model_module, name: "Cargo Module")
      create(:module_hardpoint, model: galaxy, model_module: cargo)
      import = ::Imports::HangarSync.create!(user_id: @user.id, input: [], sync_ship_components: false)

      result = ::HangarSync.new([
        {"id" => "00012350", "name" => "Galaxy - Cargo Module", "type" => "component"}
      ]).run_with_import(import)

      assert_equal ["Galaxy - Cargo Module"], result[:missing_component_vehicles]
      assert_empty @user.hangar_pledge_items
    end

    test "reports a module it cannot fit as not found rather than dropping it" do
      result = ::HangarSync.new([
        {"id" => "00012346", "name" => "Mystery Ship - Science Module", "type" => "component"}
      ]).run(@user.id)

      assert_equal ["Mystery Ship - Science Module"], result[:missing_components]
      assert_equal ["Mystery Ship - Science Module"], @user.hangar_pledge_items.ship_components.pluck(:name)
    end

    test "keeps a ship part as a ship component without fitting it" do
      result = ::HangarSync.new([
        {"id" => "00012347", "name" => "BriskAir IC-20", "type" => "component"}
      ]).run(@user.id)

      assert_empty result[:missing_components]
      assert_equal @user.hangar_pledge_items.ship_components.pluck(:id), result[:synced_ship_components]
    end

    test "leaves stored ship components alone when the run does not sync them" do
      stored = create(:hangar_pledge_item, user: @user, kind: "ship_component", name: "Sovereign IP-10")
      import = ::Imports::HangarSync.create!(user_id: @user.id, input: [], sync_ship_components: false)

      ::HangarSync.new([{"id" => "00012348", "name" => "BriskAir IC-20", "type" => "component"}])
        .run_with_import(import)

      assert_equal [stored], @user.hangar_pledge_items.ship_components.to_a
    end
  end

  # RSI lists every MPUV as one hull, with the module that tells them apart.
  class MpuvTest < HangarSyncTest
    setup do
      @mpuv = Model.find_by!(name: "MPUV")
      @cargo = Model.find_by!(name: "MPUV Cargo")
      @personnel = Model.find_by!(name: "MPUV Personnel")
    end

    private def pledge(id, *modules, hulls: 1)
      Array.new(hulls) { {"id" => id, "name" => "MPUV", "type" => "ship"} } +
        modules.map { |name| {"id" => id, "name" => name, "type" => "component"} }
    end

    private def sync(items)
      ::HangarSync.new(items).run(@user.id)
    end

    test "keeps each owned ship its pledge's module stands for" do
      owned = {"1C" => @cargo, "1P" => @personnel, "1T" => @mpuv}.map do |key, model|
        [key, create(:vehicle, user: @user, model:, wanted: false, rsi_pledge_id: "pledge-#{key}")]
      end

      result = sync(owned.flat_map { |key, _| pledge("pledge-#{key}", "MPUV-#{key} Module") })

      assert_equal owned.map { |_, vehicle| vehicle.id }.sort, result[:found_vehicles].sort
      assert_empty result[:imported_vehicles]
      assert_empty result[:moved_vehicles_to_wanted]
      assert_empty result[:missing_components]
    end

    test "adds the ship the module stands for, and keeps the module with the ship components" do
      result = sync(pledge("1", "MPUV-1C Module"))

      assert_equal [@cargo.id], Vehicle.where(id: result[:imported_vehicles]).pluck(:model_id)
      assert_equal ["MPUV-1C Module"], @user.hangar_pledge_items.ship_components.pluck(:name)
    end

    test "takes a hull without a module, or under its old name, for the MPUV" do
      result = sync(pledge("1") + [{"id" => "2", "name" => "MPUV Tractor", "type" => "ship"}])

      assert_equal [@mpuv.id, @mpuv.id], Vehicle.where(id: result[:imported_vehicles]).pluck(:model_id)
    end

    test "gives each hull of a pack its own module" do
      result = sync(pledge("1", "MPUV-1C Module", "MPUV-1P Module", hulls: 2))

      assert_equal [@cargo.id, @personnel.id].sort, Vehicle.where(id: result[:imported_vehicles]).pluck(:model_id).sort
      assert_empty result[:missing_components]
    end

    test "keeps both owned ships of a pack that lists one hull" do
      vehicles = [@cargo, @personnel].map { |model| create(:vehicle, user: @user, model:, wanted: false, rsi_pledge_id: "1") }

      result = sync(pledge("1", "MPUV-1C Module", "MPUV-1P Module"))

      assert_equal vehicles.map(&:id).sort, result[:found_vehicles].sort
      assert_empty result[:moved_vehicles_to_wanted]
      assert_empty result[:missing_components]
    end

    test "adds no ship for a module beyond the pledge's hulls, and reports it" do
      result = sync(pledge("1", "MPUV-1C Module", "MPUV-1P Module"))

      assert_equal [@cargo.id], Vehicle.where(id: result[:imported_vehicles]).pluck(:model_id)
      assert_equal ["MPUV-1P Module"], result[:missing_components]
    end

    test "takes back a ship an earlier sync swapped for the MPUV" do
      cargo = create(:vehicle, user: @user, model: @cargo, wanted: true)
      wrong = create(:vehicle, user: @user, model: @mpuv, wanted: false, rsi_pledge_id: "1")

      result = sync(pledge("1", "MPUV-1C Module"))

      assert_equal [cargo.id], result[:found_vehicles]
      assert_not cargo.reload.wanted
      assert_equal [wrong.id], result[:moved_vehicles_to_wanted]
    end
  end

  # The live game has the MPUV as one hull with modules.
  class ModularMpuvTest < HangarSyncTest
    include ModularHullHelper

    setup do
      @mpuv = Model.find_by!(name: "MPUV")
      @cargo = Model.find_by!(name: "MPUV Cargo")
      @personnel = Model.find_by!(name: "MPUV Personnel")
      @modules = create_mpuv_modules(@mpuv)
    end

    private def pledge(id, *modules, hulls: 1)
      Array.new(hulls) { {"id" => id, "name" => "MPUV", "type" => "ship"} } +
        modules.map { |name| {"id" => id, "name" => name, "type" => "component"} }
    end

    private def sync(items)
      ::HangarSync.new(items).run(@user.id)
    end

    private def modules_of(vehicle)
      vehicle.reload.model_modules.pluck(:name).sort
    end

    test "adds the hull with the module of its pledge" do
      result = sync(pledge("1", "MPUV-1C Module"))

      vehicle = @user.vehicles.find(result[:imported_vehicles].sole)
      assert_equal @mpuv, vehicle.model
      assert_equal ["MPUV-1C Module"], modules_of(vehicle)
      assert_equal vehicle.vehicle_modules.pluck(:id), result[:imported_components]
      assert_equal "1", vehicle.vehicle_modules.sole.rsi_pledge_id
      assert_empty result[:missing_components]
    end

    test "turns an owned old ship into the hull, and finds it again on the next run" do
      vehicle = create(:vehicle, user: @user, model: @cargo, name: "Stevedore", wanted: false, rsi_pledge_id: "1")

      2.times do
        result = sync(pledge("1", "MPUV-1C Module"))

        assert_equal [vehicle.id], result[:found_vehicles]
        assert_equal vehicle.vehicle_modules.pluck(:id), result[:found_components]
        assert_empty result[:imported_vehicles]
        assert_empty result[:moved_vehicles_to_wanted]
        assert_equal @mpuv, vehicle.reload.model
        assert_equal "Stevedore", vehicle.name
        assert_equal ["MPUV-1C Module"], modules_of(vehicle)
      end
    end

    test "gives each hull of a pack its own module" do
      cargo = create(:vehicle, user: @user, model: @cargo, wanted: false, rsi_pledge_id: "1")
      personnel = create(:vehicle, user: @user, model: @personnel, wanted: false, rsi_pledge_id: "1")

      result = sync(pledge("1", "MPUV-1P Module", "MPUV-1C Module", hulls: 2))

      assert_equal [cargo.id, personnel.id].sort, result[:found_vehicles].sort
      assert_equal ["MPUV-1C Module"], modules_of(cargo)
      assert_equal ["MPUV-1P Module"], modules_of(personnel)
    end

    test "gives a lone hull every module of its pledge" do
      result = sync(pledge("1", "MPUV-1C Module", "MPUV-1P Module"))

      vehicle = @user.vehicles.find(result[:imported_vehicles].sole)
      assert_equal ["MPUV-1C Module", "MPUV-1P Module"], modules_of(vehicle)
      assert_empty result[:missing_components]
    end

    test "keeps both owned ships of a pack that lists one hull" do
      vehicles = [@cargo, @personnel].map { |model| create(:vehicle, user: @user, model:, wanted: false, rsi_pledge_id: "1") }

      result = sync(pledge("1", "MPUV-1C Module", "MPUV-1P Module"))

      assert_equal vehicles.map(&:id).sort, result[:found_vehicles].sort
      assert_empty result[:moved_vehicles_to_wanted]
      assert_equal [["MPUV-1C Module"], ["MPUV-1P Module"]], vehicles.map { |vehicle| modules_of(vehicle) }
    end

    test "does not take a hull with another module for a new pledge" do
      tractor = create(:vehicle, user: @user, model: @mpuv, wanted: false, rsi_pledge_id: "gone")
      tractor.vehicle_modules.create!(model_module: @modules["1T"])

      result = sync(pledge("1", "MPUV-1C Module"))

      assert_equal [tractor.id], result[:moved_vehicles_to_wanted]
      assert_equal ["MPUV-1C Module"], modules_of(Vehicle.find(result[:imported_vehicles].sole))
      assert_equal ["MPUV-1T Module"], modules_of(tractor)
    end

    test "fits a module bought on its own to the hull the user has" do
      vehicle = create(:vehicle, user: @user, model: @mpuv, wanted: false, rsi_pledge_id: "1")

      result = sync(pledge("1", "MPUV-1T Module") + [{"id" => "2", "name" => "MPUV-1P Module", "type" => "component"}])

      assert_equal ["MPUV-1P Module", "MPUV-1T Module"], modules_of(vehicle)
      assert_equal 2, result[:imported_components].size
      assert_empty result[:missing_components]
    end

    test "still reads the module as a ship while one module is not in the live build" do
      ModelModuleBuild.where(model_module: @modules["1P"]).delete_all

      result = sync(pledge("1", "MPUV-1C Module"))

      assert_equal @cargo, Vehicle.find(result[:imported_vehicles].sole).model
    end
  end

  class CcusOnlyTest < HangarSyncTest
    setup do
      ::HangarSync.new(@input).run(@user.id)
      @vehicle_ids = @user.vehicles.reload.pluck(:id).sort
      @kept_kinds = @user.hangar_pledge_items.where.not(kind: "ccu").pluck(:id).sort
    end

    test "syncs the CCUs and leaves every ship and other item alone" do
      ccus = [{"id" => "9001", "name" => "Upgrade - Aurora MR To Cutlass Black", "type" => "ccu", "page" => 1}]
      import = ::Imports::HangarSync.create!(user_id: @user.id, input: ccus, sync_scope: "ccus", sync_ccus: true,
        unmatched_vehicles_action: "keep", add_bundled_vehicles: false)

      result = ::HangarSync.new(ccus).run_with_import(import)

      assert_equal "synced", result[:outcome]
      assert_equal ["Upgrade - Aurora MR To Cutlass Black"], @user.hangar_pledge_items.upgrades.pluck(:name)
      assert_empty result[:unchanged_vehicles]
      assert_equal @vehicle_ids, @user.vehicles.reload.pluck(:id).sort
      assert_equal @kept_kinds, @user.hangar_pledge_items.where.not(kind: "ccu").pluck(:id).sort
    end

    test "an empty list of upgrades means every CCU is gone" do
      create(:hangar_pledge_item, user: @user, kind: "ccu", name: "Upgrade - Aurora MR To Cutlass Black")
      import = ::Imports::HangarSync.create!(user_id: @user.id, input: [], sync_scope: "ccus", sync_ccus: true,
        unmatched_vehicles_action: "keep", add_bundled_vehicles: false)

      result = ::HangarSync.new([]).run_with_import(import)

      assert_equal "synced", result[:outcome]
      assert_empty @user.hangar_pledge_items.upgrades
      assert_equal @vehicle_ids, @user.vehicles.reload.pluck(:id).sort
    end
  end

  class NothingToSyncTest < HangarSyncTest
    setup do
      @input += [{"id" => "00064531", "name" => "Space Globe - Terra", "type" => "flair"}]
      ::HangarSync.new(@input).run(@user.id)
      @jav_ship = create(:vehicle, user: @user, model: Model.find_by!(slug: "aegs-javelin"), wanted: false)
      @pledge_item_ids = @user.hangar_pledge_items.pluck(:id).sort
    end

    test "an empty run touches nothing, even with paints and flair on" do
      import = ::Imports::HangarSync.create!(user_id: @user.id, input: [], unmatched_vehicles_action: "delete",
        sync_paints: true, sync_hangar_flair: true)

      result = assert_no_difference -> { Notification.where(user: @user).count } do
        ::HangarSync.new([]).run_with_import(import)
      end

      assert_equal "nothing_to_sync", result[:outcome]
      assert result.except(:outcome).values.all?(&:empty?)
      assert_predicate import.reload, :finished?
      refute_predicate @jav_ship.reload, :wanted?
      assert_equal @pledge_item_ids, @user.hangar_pledge_items.pluck(:id).sort
    end

    test "paints and flair the run does not sync are skipped, not synced" do
      pledge_items = @input.select { |item| %w[skin flair].include?(item["type"]) }
      import = ::Imports::HangarSync.create!(user_id: @user.id, input: pledge_items,
        unmatched_vehicles_action: "delete", sync_paints: false, sync_hangar_flair: false)

      result = assert_no_difference -> { Notification.where(user: @user).count } do
        ::HangarSync.new(pledge_items).run_with_import(import)
      end

      assert_equal "only_skipped_items", result[:outcome]
      assert result.except(:outcome).values.all?(&:empty?)
      refute_predicate @jav_ship.reload, :wanted?
      assert_equal @pledge_item_ids, @user.hangar_pledge_items.pluck(:id).sort
    end

    test "paints it cannot store do not make it a sync" do
      unusable = [{"id" => "", "name" => "Cutter Paint", "type" => "skin"}]
      import = ::Imports::HangarSync.create!(user_id: @user.id, input: unusable, sync_paints: true)

      result = ::HangarSync.new(unusable).run_with_import(import)

      assert_equal "nothing_to_sync", result[:outcome]
      assert_equal @pledge_item_ids, @user.hangar_pledge_items.pluck(:id).sort
    end

    test "paints the run does sync make it a sync" do
      paints = @input.select { |item| item["type"] == "skin" }
      import = ::Imports::HangarSync.create!(user_id: @user.id, input: paints, sync_paints: true)

      result = ::HangarSync.new(paints).run_with_import(import)

      assert_equal "synced", result[:outcome]
      assert_predicate result[:synced_paints], :any?
    end
  end
end
