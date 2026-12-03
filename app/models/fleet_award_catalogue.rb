# frozen_string_literal: true

# Awards most Star Citizen fleets hand out, for an admin to start from instead
# of a blank form. Adopting one copies it into the fleet in the adopter's
# language; from then on it is the fleet's own to rename or restyle.
module FleetAwardCatalogue
  Entry = Data.define(:key, :kind, :symbol, :track_key)
  Track = Data.define(:key, :symbol, :steps)

  QUALIFICATIONS = {
    "dropship_pilot" => "valkyrie",
    "capital_helmsman" => "idris",
    "combat_pilot" => "gladius",
    "turret_gunner" => "crosshairs",
    "ship_engineer" => "screwdriver-wrench",
    "boarding_specialist" => "helmet-battle",
    "eva_certified" => "user-astronaut",
    "combat_medic" => "kit-medical",
    "beacon_responder" => "siren-on",
    "recon_scout" => "radar",
    "interdiction_operator" => "satellite-dish",
    "jump_point_navigator" => "planet-ringed",
    "mining_operator" => "pickaxe",
    "salvage_operator" => "recycle",
    "cargo_hauler" => "container-storage",
    "flight_instructor" => "chalkboard-user"
  }.freeze

  COMMENDATIONS = {
    "medal_of_valor" => "medal",
    "distinguished_flying_cross" => "award",
    "ace" => "bullseye-pointer",
    "high_value_target" => "location-crosshairs",
    "lifesaver" => "hand-holding-heart",
    "wounded_in_action" => "star-of-life",
    "pathfinder" => "route",
    "master_hauler" => "pallet-boxes",
    "quantainium_run" => "diamond-exclamation",
    "xenothreat_defender" => "shield-halved",
    "jumptown_survivor" => "skull",
    "operation_leader" => "calendar-star",
    "recruiter" => "user-plus",
    "mentor" => "handshake-angle",
    "veteran" => "hourglass-clock",
    "founding_member" => "ribbon"
  }.freeze

  TRACKS = [
    Track.new(key: "navy", symbol: "idris",
      steps: %w[cadet ensign lieutenant lieutenant_commander commander captain]),
    Track.new(key: "marines", symbol: "person-rifle",
      steps: %w[private corporal sergeant staff_sergeant lieutenant captain]),
    Track.new(key: "industry", symbol: "helmet-safety",
      steps: %w[apprentice operator specialist foreman overseer]),
    Track.new(key: "cargo", symbol: "boxes-stacked",
      steps: %w[loader hauler freighter_captain convoy_master quartermaster]),
    Track.new(key: "trade", symbol: "money-bill-trend-up",
      steps: %w[junior_trader trader merchant broker trade_magnate])
  ].freeze

  module_function

  def entries
    [
      *QUALIFICATIONS.map { |key, symbol| Entry.new(key:, kind: "qualification", symbol:, track_key: nil) },
      *COMMENDATIONS.map { |key, symbol| Entry.new(key:, kind: "commendation", symbol:, track_key: nil) }
    ]
  end

  def track(key)
    TRACKS.find { |track| track.key == key }
  end

  def entry(key)
    entries.find { |entry| entry.key == key }
  end

  def keys
    entries.map(&:key) + TRACKS.map(&:key)
  end

  def name(key)
    I18n.t("fleet_awards.catalogue.awards.#{key}.name")
  end

  def description(key)
    I18n.t("fleet_awards.catalogue.awards.#{key}.description")
  end

  def track_name(key)
    I18n.t("fleet_awards.catalogue.tracks.#{key}.name")
  end

  # A step is named within its track: a navy Lieutenant and a marine
  # Lieutenant are two awards, so the key carries the track.
  def step_key(track_key, step)
    "#{track_key}.#{step}"
  end

  def step_name(track_key, step)
    I18n.t("fleet_awards.catalogue.tracks.#{track_key}.steps.#{step}")
  end

  # Copies what was asked for that the fleet does not hold yet, so adopting
  # the same key twice is harmless. Returns the awards it created.
  def adopt!(fleet, keys)
    unknown = Array(keys) - self.keys
    raise ArgumentError, "unknown catalogue keys: #{unknown.join(", ")}" if unknown.any?

    created = []

    FleetAward.transaction do
      # Two adoptions at once would both see a key as missing; the lock makes
      # the second one find what the first created.
      fleet.lock!

      Array(keys).uniq.each do |key|
        if (catalogue_track = track(key))
          created.concat(adopt_track!(fleet, catalogue_track))
        else
          created << adopt_entry!(fleet, entry(key))
        end
      end
    end

    created.compact
  end

  def adopt_entry!(fleet, entry)
    return if fleet.fleet_awards.exists?(catalogue_key: entry.key)

    fleet.fleet_awards.create!(
      kind: entry.kind,
      name: unique_name(fleet, name(entry.key)),
      description: description(entry.key),
      symbol: entry.symbol,
      catalogue_key: entry.key
    )
  end

  def adopt_track!(fleet, catalogue_track)
    fleet_track = fleet.fleet_award_tracks.find_by(catalogue_key: catalogue_track.key) ||
      fleet.fleet_award_tracks.create!(
        name: unique_track_name(fleet, track_name(catalogue_track.key)),
        catalogue_key: catalogue_track.key
      )

    catalogue_track.steps.filter_map do |step|
      key = step_key(catalogue_track.key, step)
      next if fleet.fleet_awards.exists?(catalogue_key: key)

      fleet.fleet_awards.create!(
        kind: "rank",
        fleet_award_track: fleet_track,
        name: unique_name(fleet, step_name(catalogue_track.key, step), track: fleet_track),
        symbol: catalogue_track.symbol,
        catalogue_key: key
      )
    end
  end

  # Award names are unique in a fleet's list or track, and a fleet may already
  # have made its own "Combat Medic"; the copy steps aside rather than failing
  # the batch.
  def unique_name(fleet, base, track: nil)
    taken = fleet.fleet_awards.where(fleet_award_track: track)
    candidate = base
    counter = 2
    while taken.where("lower(name) = ?", candidate.downcase).exists?
      candidate = "#{base} #{counter}"
      counter += 1
    end
    candidate
  end

  def unique_track_name(fleet, base)
    candidate = base
    counter = 2
    while fleet.fleet_award_tracks.where("lower(name) = ?", candidate.downcase).exists?
      candidate = "#{base} #{counter}"
      counter += 1
    end
    candidate
  end
end
