# frozen_string_literal: true

module GameSync
  # The log entry title for a synced session, built from the stored session in
  # the reader's locale rather than stored as text in one language.
  class SessionTitle
    def initialize(data)
      @data = (data || {}).with_indifferent_access
    end

    def to_s
      from = place_name(@data[:start_location])
      to = place_name(@data[:end_location])

      if from && to && from != to
        I18n.t("game_sync.title.route", from:, to:, duration:)
      elsif from || to
        I18n.t("game_sync.title.at", place: to || from, duration:)
      else
        I18n.t("game_sync.title.plain", duration:)
      end
    end

    private def place_name(place)
      place&.dig(:display_name).presence
    end

    private def duration
      started_at = Time.zone.parse(@data[:started_at].to_s)
      ended_at = Time.zone.parse(@data[:ended_at].to_s)
      minutes = (started_at && ended_at) ? [((ended_at - started_at) / 60).round, 0].max : 0
      hours, minutes = minutes.divmod(60)

      if hours.positive?
        I18n.t("game_sync.duration.hours_minutes", hours:, minutes:)
      else
        I18n.t("game_sync.duration.minutes", minutes:)
      end
    end
  end
end
