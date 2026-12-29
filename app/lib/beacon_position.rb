# frozen_string_literal: true

# Where a beacon's caller stands to the metre, as the game's /showlocation gives
# it. Rebuilt from these fields alone, like SquadStatus.
module BeaconPosition
  SYSTEMS = %w[stanton pyro nyx].freeze
  # Metres; well beyond the edge of every system.
  MAX_COORDINATE = 1e13
  # Milliseconds; the largest integer every JSON client can read.
  MAX_GAME_TIME = 2**53 - 1

  module_function

  def sanitize(raw)
    return unless raw.is_a?(Hash) && SYSTEMS.include?(raw["system"])

    pos = raw["pos"]
    at = moment(raw["at"])
    return unless at && pos.is_a?(Array) && pos.size == 3 && pos.all? { |value| coordinate?(value) }

    {
      "system" => raw["system"],
      "body" => SquadStatus.identifier(raw["body"]),
      "at" => at,
      "gameTime" => (raw["gameTime"] if raw["gameTime"].is_a?(Integer) && raw["gameTime"].between?(0, MAX_GAME_TIME)),
      "pos" => pos.map(&:to_f)
    }
  end

  # To the millisecond: the ground of a planet moves hundreds of metres a second,
  # and this is the moment the coordinates were true.
  def moment(value)
    Time.iso8601(value).utc.iso8601(3) if value.is_a?(String)
  rescue ArgumentError
    nil
  end

  def coordinate?(value)
    (value.is_a?(Integer) || value.is_a?(Float)) && value.finite? && value.abs <= MAX_COORDINATE
  end
end
