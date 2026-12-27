# frozen_string_literal: true

# What a squad member may tell the others about themselves. Whatever the client
# sends is rebuilt from these fields alone, numbers clamped and strings
# checked, so a broadcast can never carry more than a vitals card shows.
module SquadStatus
  CONDITIONS = %w[ok downed dead unknown].freeze
  MAX_BYTES = 2048
  MAX_GAUGE = 1000
  MAX_HEART_RATE = 300
  IDENTIFIER = /\A[A-Za-z0-9_]{1,128}\z/
  CLASS_NAME = /\A[A-Za-z0-9_]{1,64}\z/
  MAX_DISPLAY_NAME = 128
  MAX_ETA = 86_400

  module_function

  def sanitize(raw)
    return unless raw.is_a?(Hash)

    {
      "condition" => CONDITIONS.include?(raw["condition"]) ? raw["condition"] : "unknown",
      "since" => time(raw["since"]),
      "health" => gauge(raw["health"]),
      "oxygen" => gauge(raw["oxygen"]),
      "heartRate" => number(raw["heartRate"], MAX_HEART_RATE)&.round,
      "breathable" => boolean(raw["breathable"]),
      "ship" => ship(raw["ship"]),
      "location" => location(raw["location"]),
      "quantumTravel" => quantum_travel(raw["quantumTravel"])
    }
  end

  def gauge(raw)
    return unless raw.is_a?(Hash)

    current = number(raw["current"], MAX_GAUGE)
    max = number(raw["max"], MAX_GAUGE)
    {"current" => current, "max" => max} if current && max
  end

  def ship(raw)
    return unless raw.is_a?(Hash) && raw["className"].is_a?(String) && raw["className"].match?(CLASS_NAME)

    {
      "className" => raw["className"],
      "hull" => number(raw["hull"], 1),
      "shields" => number(raw["shields"], 1),
      "underFire" => boolean(raw["underFire"])
    }
  end

  def location(raw)
    return unless raw.is_a?(Hash) && raw["id"].is_a?(String) && raw["id"].match?(IDENTIFIER)

    name = raw["displayName"].is_a?(String) ? raw["displayName"].gsub(/[[:cntrl:]]/, "").strip.first(MAX_DISPLAY_NAME) : nil
    {"id" => raw["id"], "displayName" => name.presence}
  end

  def quantum_travel(raw)
    return unless raw.is_a?(Hash)

    {
      "etaSeconds" => number(raw["etaSeconds"], MAX_ETA),
      "destination" => location(raw["destination"])
    }
  end

  def boolean(raw)
    raw if [true, false].include?(raw)
  end

  def number(raw, max)
    finite = raw.is_a?(Integer) || (raw.is_a?(Float) && raw.finite?)
    return unless finite

    raw.clamp(0, max)
  end

  def time(raw)
    return unless raw.is_a?(String)

    Time.iso8601(raw).utc.iso8601
  rescue ArgumentError
    nil
  end
end
