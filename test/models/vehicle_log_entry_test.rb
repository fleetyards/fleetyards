# frozen_string_literal: true

require "test_helper"

class VehicleLogEntryTest < ActiveSupport::TestCase
  test "dates a new entry now when no date is given" do
    freeze_time do
      entry = create(:vehicle_log_entry, logged_at: nil)

      assert_equal Time.current, entry.logged_at
    end
  end

  test "requires a title" do
    entry = build(:vehicle_log_entry, title: "")

    assert_not entry.valid?
    assert entry.errors.added?(:title, :blank)
  end

  test "counts the public entries on the vehicle" do
    vehicle = create(:vehicle)
    entry = create(:vehicle_log_entry, :public, vehicle:)
    create(:vehicle_log_entry, vehicle:)

    assert_equal 1, vehicle.reload.public_log_entries_count

    entry.update!(public: false)
    assert_equal 0, vehicle.reload.public_log_entries_count

    entry.update!(public: true)
    entry.destroy!
    assert_equal 0, vehicle.reload.public_log_entries_count
  end

  test "leaves the vehicle untouched by a private entry" do
    vehicle = create(:vehicle, updated_at: 1.day.ago)

    assert_no_changes -> { vehicle.reload.updated_at } do
      create(:vehicle_log_entry, vehicle:)
    end
  end

  test "goes with its vehicle through the bulk delete" do
    entry = create(:vehicle_log_entry)

    Vehicle.delete_with_dependents([entry.vehicle_id])

    assert_not VehicleLogEntry.exists?(entry.id)
  end

  test "the bulk delete drops a vehicle's picture without loading the vehicle" do
    vehicle = create(:vehicle)
    vehicle.update!(image: ActiveStorage::Blob.create_and_upload!(
      io: file_fixture("ship.jpg").open, filename: "ship.jpg", content_type: "image/jpeg"
    ).signed_id)

    assert_difference -> { ActiveStorage::Attachment.where(record: vehicle, name: "image").count }, -1 do
      Vehicle.delete_with_dependents([vehicle.id])
    end
  end

  test "without_test_channels keeps manual and live entries and drops PTU ones" do
    vehicle = create(:vehicle)
    manual = create(:vehicle_log_entry, vehicle:)
    live = create(:vehicle_log_entry, :game_sync, vehicle:)
    ptu = create(:vehicle_log_entry, :game_sync, vehicle:, channel: "ptu")

    entries = vehicle.log_entries.without_test_channels

    assert_includes entries, manual
    assert_includes entries, live
    assert_not_includes entries, ptu
  end

  test "a session ID is only used once per vehicle" do
    entry = create(:vehicle_log_entry, :game_sync)

    assert_raises(ActiveRecord::RecordNotUnique) do
      create(:vehicle_log_entry, :game_sync, vehicle: entry.vehicle, external_id: entry.external_id)
    end
  end

  test "a synced entry keeps the title its owner wrote" do
    entry = create(:vehicle_log_entry, :game_sync, title: "Flight, 0 min", data: {"started_at" => "2026-12-04T18:00:00Z"})

    assert_equal "Flight, 0 min", entry.display_title

    entry.update!(title: "Maiden voyage")

    assert_equal "Maiden voyage", entry.reload.display_title
    assert entry.data["title_edited"]
  end

  test "saving a synced entry with the title it was shown is not an edit" do
    data = {"start_location" => {"display_name" => "Lorville"}, "started_at" => "2026-12-04T18:00:00Z", "ended_at" => "2026-12-04T18:30:00Z"}
    entry = create(:vehicle_log_entry, :game_sync, title: "Flight at Lorville, 30 min", data:)

    I18n.with_locale(:de) { entry.update!(title: entry.display_title, public: true) }

    entry.reload

    assert_equal "Flight at Lorville, 30 min", entry.title
    assert_nil entry.data["title_edited"]
    assert_equal "Flug bei Lorville, 30 Min.", I18n.with_locale(:de) { entry.display_title }
  end
end
