# frozen_string_literal: true

class VehicleLogEntry < ApplicationRecord
  # No `touch`: no vehicle payload carries the log, and touching would run the
  # vehicle's broadcasts and fleet update for every entry written.
  belongs_to :vehicle

  enum :source, {manual: 0, game_sync: 1}, prefix: true
  enum :channel, {live: 0, ptu: 1, eptu: 2}, prefix: true

  SOURCES = sources.keys.freeze
  CHANNELS = channels.keys.freeze
  # Test builds keep their own hangar, so their sessions stay out of the log
  # unless asked for.
  TEST_CHANNELS = %w[ptu eptu].freeze

  scope :public_entries, -> { where(public: true) }
  scope :without_test_channels, -> { where(channel: nil).or(where.not(channel: TEST_CHANNELS)) }
  scope :chronological, -> { order(logged_at: :desc, created_at: :desc) }

  before_validation -> { self.logged_at ||= Time.current }, on: :create

  after_commit :refresh_public_count, if: :public_count_affected?

  validates :title, presence: true, length: {maximum: 255}

  # A synced entry's title is generated in the reader's language until the
  # owner writes their own. The editor sends back the title it was shown, so a
  # save that only changes the body or visibility carries the generated title
  # in the reader's language, which is not an edit.
  before_save :track_title_edit,
    if: -> { source_game_sync? && persisted? && will_save_change_to_title? && !data&.dig("title_edited") }

  def display_title
    return title unless source_game_sync? && data.present? && !data["title_edited"]

    GameSync::SessionTitle.new(data).to_s
  end
  validates :logged_at, presence: true

  private def track_title_edit
    if data.present? && title == GameSync::SessionTitle.new(data).to_s
      restore_attributes([:title])
    else
      self.data = (data || {}).merge("title_edited" => true)
    end
  end

  private def public_count_affected?
    destroyed? ? public? : saved_change_to_public?
  end

  # Written without callbacks for the reason `touch` is left off above; the
  # timestamp still moves so the cached public payloads pick the count up. The
  # row lock makes two writes to one log count one after the other, so the
  # earlier count can never land last.
  private def refresh_public_count
    Vehicle.transaction do
      # Locked as it is found, so a vehicle deleted meanwhile is simply gone
      # rather than an error on a write that already committed.
      vehicle = Vehicle.lock.find_by(id: vehicle_id)
      next if vehicle.blank?

      vehicle.update_columns(
        public_log_entries_count: vehicle.public_log_entries.count,
        updated_at: Time.current
      )
    end
  end
end
