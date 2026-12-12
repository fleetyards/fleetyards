# frozen_string_literal: true

require "test_helper"
require_relative "../../support/legacy_manufacturer_duplicates"

module Manufacturers
  class DeduplicatorTest < ActiveSupport::TestCase
    include LegacyManufacturerDuplicates

    # The service looks for collisions across the whole table, so anything left
    # behind by another run would decide the winners instead of the fixtures.
    #
    # The duplicates it cleans up are ones the database now refuses to hold, so
    # the index comes off for the duration of each test.
    setup do
      Manufacturer.delete_all
      allow_duplicate_manufacturer_slugs
    end

    # Counted off the notification because the suite runs on the Sidekiq adapter,
    # which the Active Job test helpers refuse.
    private def purges_enqueued
      count = 0
      callback = lambda do |*, payload|
        count += 1 if payload[:job].is_a?(ActiveStorage::PurgeJob)
      end

      ActiveSupport::Notifications.subscribed(callback, "enqueue.active_job") { yield }

      count
    end

    test "#call renames a record the export mislabelled" do
      manufacturer = create(:manufacturer, code: "MXOX", name: "Aegis Dynamics")

      result = ::Manufacturers::Deduplicator.new(corrections: {"MXOX" => "maxOx"}).call

      assert_equal "maxOx", manufacturer.reload.name
      assert_equal ["MXOX"], result.renamed
    end

    test "#call leaves a name that is already correct" do
      create(:manufacturer, code: "MXOX", name: "maxOx")

      result = ::Manufacturers::Deduplicator.new(corrections: {"MXOX" => "maxOx"}).call

      assert_empty result.renamed
    end

    test "#call drops a placeholder record nothing points at" do
      create(:manufacturer, code: "TRAS", name: "Aegis Dynamics")

      result = ::Manufacturers::Deduplicator.new(dropped_codes: ["TRAS"]).call

      assert_nil Manufacturer.find_by(code: "TRAS")
      assert_equal ["TRAS"], result.dropped
    end

    # A placeholder that somehow acquired items is one somebody is using, and
    # deleting it would nullify their manufacturer.
    test "#call keeps a record marked for dropping when something points at it" do
      manufacturer = create(:manufacturer, code: "TRAS", name: "Aegis Dynamics")
      create(:component, manufacturer:)

      result = ::Manufacturers::Deduplicator.new(dropped_codes: ["TRAS"]).call

      assert_equal manufacturer, Manufacturer.find_by(code: "TRAS")
      assert_empty result.dropped
    end

    test "#call takes equipment off a row a nil ref filed it under" do
      misfiled = create(:manufacturer, name: "Gallenson Tactical", sc_ref: nil)
      equipment = create(:equipment, manufacturer: misfiled)
      build = create(:equipment_build, equipment:, manufacturer: misfiled, version: "9.9.9-live.1")

      result = ::Manufacturers::Deduplicator.new(misfiled_slugs: ["gallenson-tactical"]).call

      assert_nil equipment.reload.manufacturer_id
      assert_nil build.reload.manufacturer_id
      assert_equal ["gallenson-tactical"], result.released
    end

    test "#call leaves the equipment of a row the export points at" do
      maker = create(:manufacturer, name: "Gallenson Tactical", sc_ref: "00000000-0000-0000-0000-0000000000aa")
      equipment = create(:equipment, manufacturer: maker)

      result = ::Manufacturers::Deduplicator.new(misfiled_slugs: ["gallenson-tactical"]).call

      assert_equal maker, equipment.reload.manufacturer
      assert_empty result.released
    end

    test "#call drops a released row listed as abandoned" do
      misfiled = create(:manufacturer, name: "Gallenson Tactical", code: nil, sc_ref: nil)
      create(:equipment, manufacturer: misfiled)

      result = ::Manufacturers::Deduplicator.new(
        misfiled_slugs: ["gallenson-tactical"],
        abandoned_slugs: ["gallenson-tactical"]
      ).call

      assert_nil Manufacturer.find_by(id: misfiled.id)
      assert_equal ["gallenson-tactical"], result.abandoned
    end

    test "#call drops an abandoned row with nothing on it" do
      row = create(:manufacturer, name: "Max Ox", code: nil, sc_ref: nil, rsi_id: nil)

      result = ::Manufacturers::Deduplicator.new(abandoned_slugs: ["max-ox"]).call

      assert_nil Manufacturer.find_by(id: row.id)
      assert_equal ["max-ox"], result.abandoned
    end

    test "#call keeps an abandoned row something points at" do
      row = create(:manufacturer, name: "Max Ox", code: nil, sc_ref: nil, rsi_id: nil)
      create(:component, manufacturer: row)

      result = ::Manufacturers::Deduplicator.new(abandoned_slugs: ["max-ox"]).call

      assert Manufacturer.exists?(row.id)
      assert_empty result.abandoned
    end

    test "#call keeps an abandoned row the RSI sync would recreate" do
      row = create(:manufacturer, name: "Xi'An", code: nil, sc_ref: nil, rsi_id: 20)

      ::Manufacturers::Deduplicator.new(abandoned_slugs: ["xi-an"]).call

      assert Manufacturer.exists?(row.id)
    end

    test "#call keeps an abandoned row holding an uploaded logo" do
      row = create(:manufacturer, name: "Talon Weapon Systems", code: nil, sc_ref: nil, rsi_id: nil)
      row.logo.attach(io: StringIO.new("logo"), filename: "logo.png", content_type: "image/png")

      ::Manufacturers::Deduplicator.new(abandoned_slugs: ["talon-weapon-systems"]).call

      assert Manufacturer.exists?(row.id)
    end

    test "#call keeps an abandoned row with written text" do
      row = create(:manufacturer, name: "Max Ox", code: nil, sc_ref: nil, rsi_id: nil, description: "Coolers.")

      ::Manufacturers::Deduplicator.new(abandoned_slugs: ["max-ox"]).call

      assert Manufacturer.exists?(row.id)
    end

    test "#call drops an abandoned row whose description is empty" do
      row = create(:manufacturer, name: "Quirinus Tech", code: nil, sc_ref: nil, rsi_id: nil, description: "")

      ::Manufacturers::Deduplicator.new(abandoned_slugs: ["quirinus-tech"]).call

      assert_nil Manufacturer.find_by(id: row.id)
    end

    test "#call keeps an abandoned row whose icon an admin uploaded" do
      row = create(:manufacturer, name: "Max Ox", code: nil, sc_ref: nil, rsi_id: nil, icon_overridden: true)

      ::Manufacturers::Deduplicator.new(abandoned_slugs: ["max-ox"]).call

      assert Manufacturer.exists?(row.id)
    end

    test "#call clears the placeholder from a row with no code" do
      placeholder = "ui/sharedassets/manufacturerlogos/unknownmanufacturer_256.tif"
      row = create(:manufacturer, name: "Max Ox", code: nil, icon_path: placeholder)

      ::Manufacturers::Deduplicator.new(placeholder_icon: placeholder, placeholder_icon_keepers: ["UNKN"]).call

      assert_nil row.reload.icon_path
    end

    test "#call takes the attached placeholder off the maker" do
      placeholder = "ui/sharedassets/manufacturerlogos/unknownmanufacturer_256.tif"
      maker = create(:manufacturer, code: "VPW", icon_path: placeholder)
      maker.icon.attach(io: StringIO.new("icon"), filename: "icon.png", content_type: "image/png")

      purges = purges_enqueued { ::Manufacturers::Deduplicator.new(placeholder_icon: placeholder).call }

      assert_equal 1, purges
      assert_not maker.reload.icon.attached?
    end

    test "#plan leaves the attached placeholder in place and enqueues no purge" do
      placeholder = "ui/sharedassets/manufacturerlogos/unknownmanufacturer_256.tif"
      maker = create(:manufacturer, code: "VPW", icon_path: placeholder)
      maker.icon.attach(io: StringIO.new("icon"), filename: "icon.png", content_type: "image/png")

      purges = purges_enqueued { ::Manufacturers::Deduplicator.new(placeholder_icon: placeholder).plan }

      assert_equal 0, purges
      assert_predicate maker.reload.icon, :attached?
      assert_equal placeholder, maker.icon_path
    end

    test "#plan runs every phase the real run does" do
      row = create(:manufacturer, name: "Max Ox", code: nil, sc_ref: nil, rsi_id: nil)

      plan = ::Manufacturers::Deduplicator.new(abandoned_slugs: ["max-ox"]).plan

      assert_equal ["max-ox"], plan[:abandoned]
      assert Manufacturer.exists?(row.id)
    end

    test "#call warns when an alias merge loses the export ref" do
      create(:manufacturer, code: "MISC", name: "MISC", sc_ref: "00000000-0000-0000-0000-0000000000aa")
      create(:manufacturer, code: "MIS", name: "Musashi", sc_ref: "00000000-0000-0000-0000-0000000000bb")
      lines = []

      ::Manufacturers::Deduplicator.new(
        aliased_codes: {"MIS" => "MISC"},
        logger: ->(message) { lines << message }
      ).call

      assert(lines.any? { |line| line.include?("WARNING") && line.include?("0000000000bb") })
    end

    test "#call clears the placeholder icon path from a maker" do
      placeholder = "ui/sharedassets/manufacturerlogos/unknownmanufacturer_256.tif"
      maker = create(:manufacturer, code: "VPW", icon_path: placeholder)
      unknown = create(:manufacturer, code: "UNKN", icon_path: placeholder)

      result = ::Manufacturers::Deduplicator.new(
        placeholder_icon: placeholder,
        placeholder_icon_keepers: ["UNKN"]
      ).call

      assert_nil maker.reload.icon_path
      assert_equal placeholder, unknown.reload.icon_path
      assert_equal ["VPW"], result.icons_cleared
    end

    test "#call leaves a placeholder path on a maker whose icon an admin set" do
      placeholder = "ui/sharedassets/manufacturerlogos/unknownmanufacturer_256.tif"
      maker = create(:manufacturer, code: "VPW", icon_path: placeholder, icon_overridden: true)

      ::Manufacturers::Deduplicator.new(placeholder_icon: placeholder).call

      assert_equal placeholder, maker.reload.icon_path
    end

    test "#call merges two manufacturers sharing a name onto one row" do
      keep = create(:manufacturer, name: "Gatac Manufacture", code: "GAMA", rsi_id: 93)
      drop = create(:manufacturer, name: "Gatac Manufacture", code: "GAM", rsi_id: nil)

      ::Manufacturers::Deduplicator.new.call

      assert_equal [keep.id], Manufacturer.where(name: "Gatac Manufacture").ids
      assert_nil Manufacturer.find_by(id: drop.id)
    end

    test "#call repoints every association of a merged manufacturer" do
      keep = create(:manufacturer, name: "Klaus & Werner", code: "KLA", rsi_id: 1)
      drop = create(:manufacturer, name: "Klaus & Werner", code: nil)

      component = create(:component, manufacturer: drop)
      equipment = create(:equipment, manufacturer: drop)
      equipment_build = create(:equipment_build, manufacturer: drop)
      model = create(:model, manufacturer: drop)

      ::Manufacturers::Deduplicator.new.call

      assert_equal keep, component.reload.manufacturer
      assert_equal keep, equipment.reload.manufacturer
      assert_equal keep, equipment_build.reload.manufacturer
      assert_equal keep, model.reload.manufacturer
    end

    # What an admin curated cannot be rebuilt from the export, so it decides the
    # winner before row counts do.
    test "#call keeps the curated row even when the other carries more records" do
      curated = create(:manufacturer, name: "Sakura Sun", code: "SASU", rsi_id: 7)
      busier = create(:manufacturer, name: "Sakura Sun", code: "ROO", rsi_id: nil)
      create_list(:component, 3, manufacturer: busier)

      ::Manufacturers::Deduplicator.new.call

      assert_equal [curated.id], Manufacturer.where(name: "Sakura Sun").ids
      assert_equal 3, curated.reload.components.count
    end

    test "#call prefers the row carrying more records when neither is curated" do
      lean = create(:manufacturer, name: "Sakura Sun", code: "ROO", rsi_id: nil)
      busier = create(:manufacturer, name: "Sakura Sun", code: "SASU", rsi_id: nil)
      create_list(:component, 2, manufacturer: busier)

      ::Manufacturers::Deduplicator.new.call

      assert_equal [busier.id], Manufacturer.where(name: "Sakura Sun").ids
      assert_nil Manufacturer.find_by(id: lean.id)
    end

    test "#call collapses a group of four onto a single row" do
      keep = create(:manufacturer, name: "Aegis Dynamics", code: "AEGS", rsi_id: 12)
      3.times { |index| create(:manufacturer, name: "Aegis Dynamics", code: "DUP#{index}") }

      ::Manufacturers::Deduplicator.new.call

      assert_equal [keep.id], Manufacturer.where(name: "Aegis Dynamics").ids
    end

    # Eleven of the pairs in the table are this kind rather than an exact repeat,
    # and grouping by name would walk straight past them.
    test "#call merges rows whose names differ only by case" do
      keep = create(:manufacturer, name: "Gyson Inc.", rsi_id: 4)
      drop = create(:manufacturer, name: "GYSON INC")
      create(:component, manufacturer: drop)

      ::Manufacturers::Deduplicator.new.call

      assert_equal [keep.id], Manufacturer.where(slug: keep.slug).ids
      assert_equal 1, keep.reload.components.count
    end

    test "#call merges rows whose names differ only by trailing space" do
      keep = create(:manufacturer, name: "Basilisk ", rsi_id: 5)
      drop = create(:manufacturer, name: "Basilisk")

      ::Manufacturers::Deduplicator.new.call

      assert_nil Manufacturer.find_by(id: drop.id)
      assert_equal keep.id, Manufacturer.find_by(slug: "basilisk").id
    end

    # The curated row wins, and it is not always the one spelled properly.
    test "#call trims the surviving name" do
      create(:manufacturer, name: "Juno Starwerk ", rsi_id: 6)
      create(:manufacturer, name: "Juno Starwerk")

      ::Manufacturers::Deduplicator.new.call

      assert_equal "Juno Starwerk", Manufacturer.find_by(slug: "juno-starwerk").name
    end

    test "#call leaves manufacturers with distinct names alone" do
      create(:manufacturer, name: "Aegis Dynamics", code: "AEGS")
      create(:manufacturer, name: "maxOx", code: "MXOX")

      result = ::Manufacturers::Deduplicator.new.call

      assert_equal 2, Manufacturer.where(name: ["Aegis Dynamics", "maxOx"]).count
      assert_empty result.merged
    end

    # Corrections run first on purpose: renaming MXOX out of the Aegis group is
    # what stops the merge folding a different manufacturer into it.
    test "#call renames before merging so a corrected row is not merged away" do
      aegis = create(:manufacturer, name: "Aegis Dynamics", code: "AEGS", rsi_id: 12)
      maxox = create(:manufacturer, name: "Aegis Dynamics", code: "MXOX")
      create_list(:component, 2, manufacturer: maxox)

      ::Manufacturers::Deduplicator.new(corrections: {"MXOX" => "maxOx"}).call

      assert_equal "maxOx", maxox.reload.name
      assert_equal 2, maxox.components.count
      assert_equal [aegis.id], Manufacturer.where(name: "Aegis Dynamics").ids
    end

    # The pair the table cannot group: the RSI matrix calls the company "MISC"
    # and the export calls it "MIS", so neither the code nor the slug matches and
    # both the name grouping and the slug grouping walk straight past them.
    test "#call merges a manufacturer the export filed under a second code" do
      keep = create(:manufacturer, name: "MISC", code: "MISC", rsi_id: 4)
      drop = create(:manufacturer, name: "Musashi Industrial & Starflight Concern", code: "MIS")
      component = create(:component, manufacturer: drop)

      result = ::Manufacturers::Deduplicator.new(aliased_codes: {"MIS" => "MISC"}).call

      assert_nil Manufacturer.find_by(id: drop.id)
      assert_equal keep, component.reload.manufacturer
      assert_equal ["MIS"], result.aliased
    end

    # The pair names the survivor rather than scoring it, so a cleanup cannot
    # change the slug the public API and every saved filter already use.
    test "#call keeps the aliased target even when the other row scores better" do
      keep = create(:manufacturer, name: "MISC", code: "MISC", rsi_id: nil)
      drop = create(:manufacturer, name: "Musashi Industrial & Starflight Concern",
        code: "MIS", rsi_id: 4)
      create_list(:component, 3, manufacturer: drop)

      ::Manufacturers::Deduplicator.new(aliased_codes: {"MIS" => "MISC"}).call

      assert_nil Manufacturer.find_by(code: "MIS")
      assert_equal "misc", keep.reload.slug
      assert_equal 3, keep.components.count
    end

    # `sc_ref` is what the next sc_data load matches on, so a merge that dropped
    # it would have the very next import mint the duplicate again.
    test "#call carries the export ref onto the surviving row" do
      keep = create(:manufacturer, name: "MISC", code: "MISC", sc_ref: nil)
      create(:manufacturer, name: "Musashi Industrial & Starflight Concern",
        code: "MIS", sc_ref: "b28a5c61")

      ::Manufacturers::Deduplicator.new(aliased_codes: {"MIS" => "MISC"}).call

      assert_equal "b28a5c61", keep.reload.sc_ref
    end

    test "#call leaves a ref the surviving row already carries" do
      keep = create(:manufacturer, name: "MISC", code: "MISC", sc_ref: "curated")
      create(:manufacturer, name: "Musashi Industrial & Starflight Concern",
        code: "MIS", sc_ref: "b28a5c61")

      ::Manufacturers::Deduplicator.new(aliased_codes: {"MIS" => "MISC"}).call

      assert_equal "curated", keep.reload.sc_ref
    end

    # The destroy purges what the loser still holds, so the export art has to
    # move across before the row goes.
    test "#call carries the export icon onto the surviving row" do
      keep = create(:manufacturer, name: "MISC", code: "MISC", icon_path: nil)
      drop = create(:manufacturer, :with_icon, name: "Musashi Industrial & Starflight Concern",
        code: "MIS")
      blob = drop.icon.blob

      ::Manufacturers::Deduplicator.new(aliased_codes: {"MIS" => "MISC"}).call

      assert_equal blob, keep.reload.icon.blob
      assert_equal drop.icon_path, keep.icon_path
      assert blob.service.exist?(blob.key), "the file behind the blob was deleted"
    end

    test "#call leaves an icon the surviving row already carries" do
      keep = create(:manufacturer, :with_icon, name: "MISC", code: "MISC")
      curated = keep.icon.blob
      create(:manufacturer, :with_icon, name: "Musashi Industrial & Starflight Concern",
        code: "MIS")

      ::Manufacturers::Deduplicator.new(aliased_codes: {"MIS" => "MISC"}).call

      assert_equal curated, keep.reload.icon.blob
    end

    # A pair pointing at a code the table does not carry is a stale entry, and
    # the row it names sits there as a duplicate in the meantime.
    test "#call reports an alias whose target no row carries" do
      drop = create(:manufacturer, name: "Musashi Industrial & Starflight Concern", code: "MIS")
      lines = []

      result = ::Manufacturers::Deduplicator.new(
        aliased_codes: {"MIS" => "MISC"},
        logger: ->(line) { lines << line }
      ).call

      assert_equal drop, Manufacturer.find_by(code: "MIS")
      assert_empty result.aliased
      assert_includes lines.join("\n"), "no row carries MISC"
    end

    test "#call leaves the table alone when nothing carries the aliased code" do
      create(:manufacturer, name: "MISC", code: "MISC")

      result = ::Manufacturers::Deduplicator.new(aliased_codes: {"MIS" => "MISC"}).call

      assert_empty result.aliased
      assert_equal 1, Manufacturer.count
    end

    # The merge repoints only the tables it is told about, and `dependent:
    # :nullify` on an association nobody declared does nothing -- so a table
    # added later would lose its manufacturer without a word. This is the guard
    # that turns that into a failing test.
    test "ASSOCIATED_MODELS covers every table referencing manufacturer_id" do
      referencing = Manufacturer.connection.tables.select do |table|
        Manufacturer.connection.columns(table).any? { |column| column.name == "manufacturer_id" }
      end

      deduplicator = ::Manufacturers::Deduplicator

      assert_equal referencing.sort,
        (deduplicator::ASSOCIATED_MODELS + deduplicator::RETIRED_COLUMN_MODELS).map(&:table_name).sort
    end

    # Nothing here is undoable once committed, and the phases feed each other, so
    # a failure partway through would leave some names corrected, some
    # placeholders gone and some collisions still standing -- a worse table to
    # recover from than the one we started with.
    test "#call undoes the earlier phases when a later one fails" do
      renamed = create(:manufacturer, code: "MXOX", name: "Aegis Dynamics")
      placeholder = create(:manufacturer, code: "TRAS", name: "Nothing points here")

      deduplicator = FailingMerge.new(
        corrections: {"MXOX" => "maxOx"},
        dropped_codes: ["TRAS"]
      )

      assert_raises(FailingMerge::Boom) { deduplicator.call }

      assert_equal "Aegis Dynamics", renamed.reload.name
      assert_equal placeholder, Manufacturer.find_by(code: "TRAS")
    end

    # Overriding the last phase is the only way in: the merge is where a real
    # failure would land, since it is the phase that destroys rows.
    class FailingMerge < ::Manufacturers::Deduplicator
      Boom = Class.new(StandardError)

      private def merge_collisions
        raise Boom
      end
    end

    # The report has to be reviewable on production before anything is
    # destroyed, so it must leave the table exactly as it found it.
    test "#plan reports the merge and rolls it back" do
      keep = create(:manufacturer, name: "Gatac Manufacture", code: "GAMA", rsi_id: 93)
      drop = create(:manufacturer, name: "Gatac Manufacture", code: "GAM")
      component = create(:component, manufacturer: drop)

      plan = nil

      assert_no_difference -> { Manufacturer.count } do
        plan = ::Manufacturers::Deduplicator.new.plan
      end

      assert_equal 2, plan[:before]
      assert_equal 1, plan[:after]
      assert_equal ["gatac-manufacture"], plan[:merged]
      assert_equal drop, component.reload.manufacturer
      assert_equal keep, Manufacturer.find(keep.id)
    end

    test "#plan reports a rename without applying it" do
      manufacturer = create(:manufacturer, code: "MXOX", name: "Aegis Dynamics")

      plan = ::Manufacturers::Deduplicator.new(corrections: {"MXOX" => "maxOx"}).plan

      assert_equal ["MXOX"], plan[:renamed]
      assert_equal "Aegis Dynamics", manufacturer.reload.name
    end

    # Renaming MXOX takes it out of the Aegis group before the merge looks, so a
    # plan that read the table as it stands would report a merge that never
    # happens. Running it for real and rolling back is what keeps it honest.
    test "#plan accounts for the renames when reporting merges" do
      create(:manufacturer, name: "Aegis Dynamics", code: "AEGS", rsi_id: 12)
      create(:manufacturer, name: "Aegis Dynamics", code: "MXOX")

      plan = ::Manufacturers::Deduplicator.new(corrections: {"MXOX" => "maxOx"}).plan

      assert_equal ["MXOX"], plan[:renamed]
      assert_empty plan[:merged]
      assert_equal 2, plan[:after]
    end

    test "#plan reports a record it would refuse to drop" do
      manufacturer = create(:manufacturer, code: "TRAS", name: "Aegis Dynamics")
      create(:component, manufacturer:)

      plan = ::Manufacturers::Deduplicator.new(dropped_codes: ["TRAS"]).plan

      assert_empty plan[:dropped]
      # Two, not one: the component's build carries the manufacturer as well,
      # which is exactly why ComponentBuild is in ASSOCIATED_MODELS.
      assert_includes plan[:log].join("\n"), "2 records still point at it"
    end

    test "#plan reports the alias merge and rolls it back" do
      create(:manufacturer, name: "MISC", code: "MISC", rsi_id: 4)
      drop = create(:manufacturer, name: "Musashi Industrial & Starflight Concern", code: "MIS")
      component = create(:component, manufacturer: drop)

      plan = nil

      assert_no_difference -> { Manufacturer.count } do
        plan = ::Manufacturers::Deduplicator.new(aliased_codes: {"MIS" => "MISC"}).plan
      end

      assert_equal ["MIS"], plan[:aliased]
      assert_equal 1, plan[:after]
      assert_equal drop, component.reload.manufacturer
    end

    test "#plan reports no record left without a manufacturer" do
      keep = create(:manufacturer, name: "Sakura Sun", code: "SASU", rsi_id: 7)
      drop = create(:manufacturer, name: "Sakura Sun", code: "ROO")
      create(:component, manufacturer: drop)
      create(:equipment, manufacturer: drop)

      plan = ::Manufacturers::Deduplicator.new.plan

      assert_equal 0, plan[:orphaned]
      assert_equal [keep.id], Manufacturer.where(slug: "sakura-sun").ids - [drop.id]
    end
  end
end
