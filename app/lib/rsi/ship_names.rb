# frozen_string_literal: true

module Rsi
  # The names RSI's pledge pages give ships whose names differ from ours, mapped
  # to the name or RSI name of our model or paint. The hangar sync and the
  # hangar import both resolve through it.
  module ShipNames
    MAPPING = {
      "A.T.L.S" => "ATLS",
      "A.T.L.S." => "ATLS",
      "A.T.L.S Geo" => "ATLS Geo",
      "A.T.L.S. Geo" => "ATLS Geo",
      "GreyCat Estate Geotack Planetary Beacon" => "Geotack Planetary Beacon",
      "GreyCat Estate Geotack-X Planetary Beacon" => "Geotack-X Planetary Beacon",
      "X1 Base" => "X1",
      "315p Explorer" => "315p",
      "325a Fighter" => "325a",
      "350r Racer" => "350r",
      "Ursa Rover" => "Ursa",
      "Ursa Rover Fortuna" => "Ursa Fortuna",
      "600i" => "600i Explorer",
      "600i Exploration Module" => "600i Explorer",
      "600i Touring Module" => "600i Touring",
      "Mercury Star Runner" => "Mercury",
      "Captured Vanduul Scythe" => "Scythe",
      "Caterpillar 2949 Best in Show" => "Caterpillar Best In Show Edition 2949",
      "Cutlass 2949 Best In Show" => "Cutlass Black Best In Show Edition 2949",
      "Dragonfly" => "Dragonfly Black",
      "F8C Lightning Civilian" => "F8C Lightning",
      "Hammerhead 2949 Best in Show" => "Hammerhead Best In Show Edition 2949",
      "Caterpillar Best In Show Edition" => "Caterpillar Best In Show Edition 2949",
      "Cutlass Black Best In Show Edition" => "Cutlass Black Best In Show Edition 2949",
      "Hammerhead Best In Show Edition" => "Hammerhead Best In Show Edition 2949",
      "Reclaimer Best In Show Edition" => "Reclaimer Best In Show Edition 2949",
      "Hercules Starlifter A2" => "A2 Hercules",
      "Hercules Starlifter C2" => "C2 Hercules",
      "Hercules Starlifter M2" => "M2 Hercules",
      "Genesis Starliner" => "Genesis",
      "F7A Hornet" => "F7A Hornet Mk I",
      "F7C Hornet" => "F7C Hornet Mk I",
      "F7C Hornet Wildfire" => "F7C Hornet Wildfire Mk I",
      "F7C-M Super Hornet" => "F7C-M Super Hornet Mk I",
      "F7C-M Super Hornet Heartseeker" => "F7C-M Super Hornet Heartseeker Mk I",
      "F7C-R Hornet Tracker" => "F7C-R Hornet Tracker Mk I",
      "F7C-S Hornet Ghost" => "F7C-S Hornet Ghost Mk I",
      "Hornet F7C" => "F7C Hornet Mk I",
      "Hornet F7C-M Heartseeker" => "F7C-M Super Hornet Heartseeker Mk I",
      "Hornet F7C Mk I" => "F7C Hornet Mk I",
      "F7A Hornet Mk 1" => "F7A Hornet Mk I",
      "F7C-M Hornet Heartseeker Mk I" => "F7C-M Super Hornet Heartseeker Mk I",
      "Hornet F7C-M Heartseeker Mk I" => "F7C-M Super Hornet Heartseeker Mk I",
      "Idris-M Frigate" => "Idris-M",
      "Idris-P Frigate" => "Idris-P",
      "Idris-K Frigate" => "Idris-P",
      "Greycat PTV" => "PTV",
      "GRIN ROC DS" => "ROC DS",
      "Greycat Industrial - ROC" => "ROC",
      "Gatac Railen" => "Railen",
      "Carrack Expedition with Pisces Expedition" => "Carrack Expedition",
      "Carrack with Pisces Expedition" => "Carrack",
      "MPUV Tractor" => "MPUV",
      "Mustang Omega : AMD Edition" => "Mustang Omega",
      "Nova Tank" => "Nova",
      "Pisces" => "C8 Pisces",
      "Pisces - Expedition" => "C8X Pisces Expedition",
      "Reclaimer 2949 Best in Show" => "Reclaimer Best In Show Edition 2949",
      "Reliant Kore - Mini Hauler" => "Reliant Kore",
      "Reliant Mako - News Van" => "Reliant Mako",
      "Reliant Sen - Researcher" => "Reliant Sen",
      "Reliant Tana - Skirmisher" => "Reliant Tana",
      "Rover" => "G12a",
      "Retaliator Base" => "Retaliator",
      "Retaliator Bomber" => "Retaliator",
      "Crusader A1 Spirit" => "A1 Spirit",
      "Crusader C1 Spirit" => "C1 Spirit",
      "Crusader E1 Spirit" => "E1 Spirit",
      "Gladius Dunlevy" => "Dunlevy",
      "Constellation Phoenix" => "Constellation Mk IV Phoenix",
      "Constellation Mk IV Phoenix Emerald" => "Constellation Phoenix Emerald",
      "Argo Mole - Carbon Edition" => "Argo Mole Carbon Edition",
      "Argo Mole - Talus Edition" => "Argo Mole Talus Edition",
      "MOLE - Carbon Edition" => "Argo Mole Carbon Edition",
      "MOLE - Talus Edition" => "Argo Mole Talus Edition",
      "Vanduul Blade" => "Blade",
      "X1 - FORCE" => "X1 Force",
      "X1 - VELOCITY" => "X1 Velocity"
    }.freeze

    # The hull each painted pledge stands for. The hangar sync and import record
    # the paint, found by the pledge's own name or through MAPPING; a buy-back
    # or an upgrade wants only the ship, so for those these win over MAPPING.
    PAINTED_HULLS = {
      "Ballista Dunestalker" => "Ballista",
      "Ballista Snowblind" => "Ballista",
      "Mustang Alpha Vindicator" => "Mustang Alpha",
      "Argo Mole - Carbon Edition" => "MOLE",
      "Argo Mole - Talus Edition" => "MOLE",
      "MOLE - Carbon Edition" => "MOLE",
      "MOLE - Talus Edition" => "MOLE",
      "Caterpillar 2949 Best in Show" => "Caterpillar",
      "Caterpillar Best In Show Edition" => "Caterpillar",
      "Cutlass 2949 Best In Show" => "Cutlass Black",
      "Cutlass Black Best In Show Edition" => "Cutlass Black",
      "Hammerhead 2949 Best in Show" => "Hammerhead",
      "Hammerhead Best In Show Edition" => "Hammerhead",
      "Reclaimer 2949 Best in Show" => "Reclaimer",
      "Reclaimer Best In Show Edition" => "Reclaimer"
    }.freeze

    MODEL_MAPPING = MAPPING.merge(PAINTED_HULLS).freeze

    # Ships sold with a different snub craft than the one their model carries,
    # keyed by the names RSI and the hangar tools give that pledge: the snub
    # craft the model carries, and the one this pledge came with instead.
    SNUB_CRAFT_SWAPS = {
      "Carrack with Pisces Expedition" => {"C8 Pisces" => "C8X Pisces Expedition"},
      "Carrack Expedition with Pisces Expedition" => {"C8 Pisces" => "C8X Pisces Expedition"},
      "Carrack w/C8X" => {"C8 Pisces" => "C8X Pisces Expedition"},
      "Carrack Expedition w/C8X" => {"C8 Pisces" => "C8X Pisces Expedition"}
    }.freeze

    # The snub crafts the first of `names` that came with a different one swaps,
    # as `{model id => model id}`, or nil when none did.
    def self.snub_craft_swaps(*names)
      snub_craft_swap_ids(names.filter_map { |name| SNUB_CRAFT_SWAPS[name.to_s.tr("–", "-").strip] }.first)
    end

    # `{model name => model name}` as `{model id => model id}`, leaving out any
    # pair that names a model we do not have.
    def self.snub_craft_swap_ids(swaps)
      return unless swaps.is_a?(Hash) && swaps.present?

      ids = Model.where(name: swaps.keys + swaps.values).pluck(:name, :id).to_h
      swaps.filter_map { |from, to| [ids[from], ids[to]] if ids[from] && ids[to] }.to_h.presence
    end

    # Every name an RSI pledge page may give a ship we call one of `names`,
    # downcased, the names themselves included.
    def self.aliases(names)
      names = names.filter_map { |name| name.presence&.strip&.downcase }

      (names + MODEL_MAPPING.filter_map { |rsi_name, name| rsi_name.downcase if names.include?(name.downcase) }).uniq
    end
  end
end
