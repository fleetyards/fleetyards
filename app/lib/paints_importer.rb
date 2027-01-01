class PaintsImporter
  # Store, hangar and game files have each spelt these paints another way, and
  # every spelling became a paint of its own. The current hangar name wins: it
  # is what a synced pledge resolves by.
  RENAMED_PAINTS = {
    "Invictus Blue & Gold" => "Invictus Blue and Gold",
    "2950 Invictus Blue and Gold" => "Invictus Blue and Gold",
    "2950 Invictus Black" => "Black",
    "2950 Invictus Light Grey" => "Light Grey",
    "2950 Invictus Sage" => "Sage",
    "2950 Invictus Storm Surge" => "Storm Surge",
    "2950 Invictus Green and Gold" => "Green and Gold",
    "2950 Invictus Light and Dark Grey" => "Light and Dark Grey",
    "2950 Invictus Dark Green v" => "Dark Green",
    "2951 Auspicious Red" => "Auspicious Red Ram",
    "2952 Auspicious Red" => "Auspicious Red Monkey",
    "2953 Auspicious Red" => "Auspicious Red Rooster",
    "2953 Auspicious Red Rooster" => "Auspicious Red Rooster",
    "2956 Auspicious Red Rat" => "Auspicious Red Rat",
    "Caterpillar Best In Show Edition 2949" => "2949 Best in Show",
    "Cutlass Black Best In Show Edition 2949" => "2949 Best in Show",
    "Hammerhead Best In Show Edition 2949" => "2949 Best in Show",
    "Reclaimer Best In Show Edition 2949" => "2949 Best in Show",
    "Caterpillar Pirate Edition" => "Pirate Edition",
    "Mole Carbon Edition" => "Carbon",
    "Mole Talus Edition" => "Talus",
    "Constellation Phoenix Emerald" => "Emerald",
    "Black Heron" => "Heron Black",
    "Orange Heron" => "Heron Orange",
    "White Heron" => "Heron White",
    "Skullcusher" => "Skullcrusher",
    "Hadinite" => "Hadanite",
    "Badlands" => "Badland",
    "Bushwhacker" => "Bushwacker",
    "Ch.iiing" => "Ch.iing",
    "Xua'cha" => "Xuā’cha"
  }.freeze

  # The hangar sells the HM6 paints for the whole series under one name, but
  # the catalogue already held them per vehicle under the names they had
  # before Anvil's rename. A name mapped to nil is a paint that model never had.
  # Variants whose paints came from the game files carry the game's spelling.
  MODEL_PAINT_NAMES = {
    "Aurora Mk I SE" => {
      "ILW Blue and Gold" => "Invictus Blue and Gold",
      "Operation Pitchfork" => "Pitchfork",
      "SXSW 2015" => "SXSW15 Commemorative"
    },
    "L-22 Alpha Wolf" => {
      "Liberty" => "\"Liberty\""
    },
    "Razor EX" => {
      "Mirai Racing" => "Racing"
    },
    "Razor LX" => {
      "Mirai Racing" => "Racing"
    },
    "Scorpius Antares" => {
      "Shock Force" => "Shockforce",
      "Stormcloud" => "Storm Cloud",
      "Sunburn" => "Sunburn White Orange"
    },
    "HM6 Auxilia" => {
      "Beachhead" => "Beachhead Camo",
      "Ice Storm" => "Ice Storm Camo",
      "Sandstorm" => "Sandstorm Camo",
      "Polar" => "Polar Camo",
      "Dunestalker" => nil,
      "Snowblind" => nil
    },
    "HM6 Ballista" => {
      "Beachhead" => "Beachhead Camo",
      "Ice Storm" => "Ice Storm Camo",
      "Sandstorm" => "Sandstorm Camo",
      "Polar" => "Polar Camo",
      "Dunestalker" => "Ballista Dunestalker",
      "Snowblind" => "Ballista Snowblind"
    },
    "HM6 Centurion" => {
      "Polar" => "Polar Camo",
      "Dunestalker" => nil,
      "Snowblind" => nil
    },
    "HM6 Spartan" => {
      "Beachhead" => "Beachhead Camo",
      "Ice Storm" => "Ice Storm Camo",
      "Sandstorm" => "Sandstorm Camo",
      "Dunestalker" => nil,
      "Snowblind" => nil
    }
  }.freeze

  # The hangar puts the year first ("2952 Best in Show") but capitalises "In" on
  # some years; older store names put it last, and 2952's carried its "Red
  # Alert" title as well. Names are matched exactly, so all of them get one form.
  BEST_IN_SHOW = /\A(?:best in show (\d{4})(?: \(red alert\))?|(\d{4}) best in show)\z/i

  # A targeted run narrows down which paints it looks at to the ones the given
  # model has, not where they land: a paint the source names for a whole series
  # belongs on every model of that series, whichever one triggered the run.
  def initialize(model: nil)
    @model = model
  end

  def run
    paints = collect_paints
    paints = paints.select { |paint| paint_for_target?(paint) } if @model.present?

    results = paints.map do |paint|
      import_paint(paint)
    end

    results.flatten!

    # A pledge for a paint the catalogue only now has was synced unlinked.
    HangarPledgeItems::PaintLinker.new.link_all if results.any? { |paint| paint[:new] && !paint[:error] }

    {
      new: {
        count: results.count { |paint| paint[:new] && !paint[:error] },
        items: results.select { |paint| paint[:new] && !paint[:error] }
      },
      new_with_error: {
        count: results.count { |paint| paint[:new] && paint[:error] },
        items: results.select { |paint| paint[:new] && paint[:error] }
      },
      existing: {
        count: results.count { |paint| paint[:paint_id].present? && !paint[:new] },
        items: results.select { |paint| paint[:paint_id].present? && !paint[:new] }
      },
      model_not_found: {
        count: results.count { |paint| paint[:model_id].blank? },
        items: results.select { |paint| paint[:model_id].blank? }
      }
    }
  end

  # A run that only found new paints is a status update; missing models and
  # import errors are the parts a human has to resolve.
  def self.actionable?(results)
    results[:new_with_error][:items].present? || results[:model_not_found][:items].present?
  end

  def self.github_issue_body(results)
    lines = []

    lines << "## New Paints (#{results[:new][:count] || 0})"
    lines << ""
    if results[:new][:items].present?
      results[:new][:items].each do |paint|
        lines << "- **#{paint[:model_name]} #{paint[:name]}**"
      end
    else
      lines << "No new Paints found"
    end

    if results[:new_with_error][:items].present?
      lines << ""
      lines << "## New Paints with Errors (#{results[:new_with_error][:count]})"
      lines << ""
      results[:new_with_error][:items].each do |paint|
        lines << "- **#{paint[:model_name]} #{paint[:name]}**"
      end
    end

    if results[:model_not_found][:items].present?
      lines << ""
      lines << "## Missing Models (#{results[:model_not_found][:count]})"
      lines << ""
      results[:model_not_found][:items].each do |paint|
        lines << "- **#{paint[:model_name]} #{paint[:name]}**"
      end
    end

    lines.join("\n")
  end

  def list_paints(filter = nil)
    collect_paints.select do |paint|
      return true if filter.blank?

      paint[:model_name].include?(filter) || paint[:name].include?(filter)
    end
  end

  # The hangar syncs hold hundreds of megabytes of JSON, almost all of it the
  # same skins repeated per user, so Postgres hands back each distinct skin
  # once rather than every sync being loaded into the worker.
  private def collect_paints
    skins = Imports::HangarSync
      .joins(Arel.sql("CROSS JOIN LATERAL jsonb_array_elements(CASE WHEN jsonb_typeof(imports.input) = 'array' THEN imports.input ELSE '[]'::jsonb END) AS item"))
      .where(Arel.sql("item->>'type' = 'skin' AND COALESCE(item->>'image', '') <> ''"))
      .distinct
      .pluck(Arel.sql("item->>'name'"), Arel.sql("item->>'image'"))

    skins
      .reject { |name, _image| placeholder_skin?(name) }
      .map { |name, image| extract_paint(name, image) }
      .uniq
  end

  # RSI ships some skins under a "[TEMP" working title before they are named.
  # They name no ship, so they would come back as a missing model on every run.
  private def placeholder_skin?(name)
    name.to_s.lstrip.start_with?("[TEMP")
  end

  private def paint_for_target?(paint)
    model_names = Array(models_mapping(paint[:model_name]))

    return true if model_names.include?(@model.name)
    return false unless resembles_target?(paint[:model_name])

    # A source name that resolves to no model at all belongs in the report as a
    # missing model -- dropping it here is what hides a gap in the mapping.
    Model.where(name: model_names).none?
  end

  private def resembles_target?(source_name)
    source = comparable_name(source_name)
    target = comparable_name(@model.name)

    source.present? && (target.include?(source) || source.include?(target))
  end

  private def comparable_name(name)
    name.to_s.downcase.gsub(/[^a-z0-9]/, "")
  end

  private def extract_paint(name, image)
    self.class.extract_paint(name, image)
  end

  # RSI's skin name split into the ship it names and the paint, both cleaned
  # of "Paint"/"Livery". Shared with `HangarPledgeItems::PaintResolver`, which
  # reads the same names off a user's pledges.
  def self.extract_paint(name, image = nil)
    name = name.tr("–", "-")
    name = name.tr(" ", " ").strip
    name_parts = name.split(" - ")

    {
      name: cleanup_name(name_parts.last),
      model_name: cleanup_name(name_parts.first),
      image:
    }
  end

  private def import_paint(paint)
    model_names = models_mapping(paint[:model_name])

    models = Model.where(name: model_names).all

    paint_name = paint_mapping(paint[:name])

    if models.blank?
      return {
        new: false,
        paint_id: nil,
        model_id: nil,
        model_name: model_names,
        name: paint_name,
        error: false
      }
    end

    models.filter_map do |model|
      name = self.class.model_paint_name(model.name, paint_name)
      next if name.nil?

      existing_paint = ModelPaint.find_by(model_id: model.id, name:)

      if existing_paint.present?
        begin
          Rsi::StoreImage.attach(existing_paint, paint[:image]) unless existing_paint.store_image.attached?
        rescue => e
          Appsignal.report_error(e)
        end

        next {
          new: false,
          paint_id: existing_paint.id,
          model_id: model.id,
          model_name: model.name,
          name:,
          error: false
        }
      end

      model_paint = ModelPaint.create!(
        model_id: model.id,
        name:,
        hidden: false,
        active: true
      )

      Rsi::StoreImage.attach(model_paint, paint[:image])

      {
        new: true,
        paint_id: 1,
        model_id: model.id,
        model_name: model.name,
        name:,
        error: false
      }
    rescue => e
      Appsignal.report_error(e)
      Rails.logger.error "Paint could not be imported: #{paint[:name]}"
      {
        new: true,
        paint_id: 1,
        model_id: model.id,
        model_name: model.name,
        name:,
        error: true
      }
    end
  end

  private def paint_mapping(name)
    self.class.paint_mapping(name)
  end

  # RSI's item name for a paint, as the catalogue names it. Shared with
  # `HangarPledgeItems::PaintResolver`, which reads the same names off pledges.
  def self.paint_mapping(name)
    name = name.tr("–", "-")

    paint_map = {
      "MTC Citizens for Prosperity Liberation" => "Citizens for Prosperity Liberation",
      "MTC Headhunters Reaper" => "Headhunters Reaper",
      "MXC Citizens for Prosperity Liberation" => "Citizens for Prosperity Liberation",
      "MXC Headhunters Reaper" => "Headhunters Reaper",
      "Aurora UEE Distinguished Service" => "UEE Distinguished Service",
      "Aurora Dread Pirate" => "Dread Pirate",
      "Arrow Citizens for Prosperity Liberation" => "Citizens for Prosperity Liberation",
      "Arrow Headhunters Reaper" => "Headhunters Reaper",
      "Spirit Citizens for Prosperity Liberation" => "Citizens for Prosperity Liberation",
      "Spirit Headhunters Reaper" => "Headhunters Reaper",
      "2950 Invictus Constellation Blue and Gold" => "Invictus Blue and Gold",
      "2950 Invictus Retaliator Midnight Blue and Gold" => "Invictus Blue and Gold",
      "Retaliator -Invictus Blue and Gold" => "Invictus Blue and Gold",
      "2950 Invictus Constellation Dark Green" => "Dark Green",
      "2950 Invictus Dark Green" => "Dark Green",
      "Retaliator Twilight" => "Twilight",
      "Retaliator Grey" => "Grey",
      "Red Alert" => "2952 Best in Show",
      "Foundation Fest" => "Foundation Festival",
      "Best in Show" => "2950 Best in Show",
      "100 Series Deck the Hull" => "Deck the Hull",
      "100 Series IceBreak" => "IceBreak",
      "100 Series Sand Wave" => "Sand Wave",
      "600i BIS 2951" => "2951 Best in Show",
      "MPUV BIS 2951" => "2951 Best in Show",
      "Mole Lovestruck" => "Lovestruck",
      "Lovestruck s" => "Lovestruck",
      "2954 Auspicious Red Dragon" => "Auspicious Red Dragon",
      "2954 Auspicious Red Dog" => "Auspicious Red Dog",
      "Origin X1 Scarlet" => "Scarlet",
      "Mercury Star Runner BIS 2951" => "2951 Best in Show",
      "Star Runner Silver Spark" => "Silver Spark",
      "Star Runner Equinox" => "Equinox",
      "Star Runner Blackguard" => "Blackguard",
      "MOLE Dolivine" => "Dolivine",
      "ROC Dolivine" => "Dolivine",
      "Prospector Dolivine" => "Dolivine",
      "MOLE Aphorite" => "Aphorite",
      "ROC Aphorite" => "Aphorite",
      "Prospector Aphorite" => "Aphorite",
      "MOLE Hadanite" => "Hadanite",
      "ROC Hadanite" => "Hadanite",
      "Prospector Hadanite" => "Hadanite",
      "Nomad Deck the Hull" => "Deck the Hull",
      "Nomad IceBreak" => "IceBreak",
      "Avenger Deck the Hull" => "Deck the Hull",
      "Avenger IceBreak" => "IceBreak",
      "Avenger Splinter" => "Splinter",
      "Avenger Olive Green" => "Olive Green",
      "Anvil Arrow UEE Unity" => "Foundation Festival",
      "Arrow Metallic Grey" => "Metallic Grey",
      "Arrow Twilight" => "Twilight",
      "Arrow Tan and Green" => "Tan and Green",
      "Arrow Light Green and Grey" => "Light Green and Grey",
      "Scrubland" => "Scrubland Camo",
      "Scorpius Blight Green" => "Blight Green",
      "Scorpius Sunburn White Orange" => "Sunburn White Orange",
      "Scorpius Stormcloud Grey" => "Stormcloud Grey",
      "Drake Cutlass Ghoulish Green" => "Ghoulish Green",
      "2950 Invictus Valkyrie Light Grey" => "Light Grey",
      "2950 Invictus Valkyrie Sage" => "Sage",
      "Valkyrie Splinter" => "Splinter",
      "2950 Invictus Freelancer Storm Surge" => "Storm Surge",
      "Starfarer Storm Surge" => "Storm Surge",
      "2950 Invictus Starfarer Light Grey" => "Light Grey",
      "2950 Invictus Starfarer Black" => "Black",
      "Hercules Starlifter Sylvan" => "Sylvan",
      "Hercules Starlifter Argent" => "Argent",
      "Hercules Starlifter Dryad" => "Dryad",
      "Hercules Starlifter BIS 2951" => "2951 Best in Show",
      "Hercules Invictus Blue and Gold" => "Invictus Blue and Gold",
      "Aurora SXSW 2015" => "SXSW 2015",
      "2950 Invictus Aurora Blue and Gold" => "Invictus Blue and Gold",
      "Hornet Mk I Invictus Blue and Gold" => "Invictus Blue and Gold",
      "Hornet Mk I - Invictus Blue and Gold" => "Invictus Blue and Gold",
      "2950 Invictus Aurora Light and Dark Grey" => "Light and Dark Grey",
      "2950 Invictus Auora Green and Gold" => "Green and Gold",
      "2950 Invictus Aurora Green and Gold" => "Green and Gold",
      "AEGIS Vulcan Hazard Yellow" => "Hazard Yellow",
      "AEGIS Vulcan CTR" => "CTR",
      "Crusader Ares Radiance" => "Radiance",
      "Crusader Ares Ember" => "Ember",
      "Freelancer - Black" => "Black",
      "Freelancer - Black Paint" => "Black",
      "Freelancer - Black Paint " => "Black",
      "600i 2953 Best in Show" => "2953 Best in Show",
      "Corsair 2953 Best in Show" => "2953 Best in Show",
      "Vulture 2953 Best in Show" => "2953 Best in Show",
      "Redeemer 2953 Best in Show" => "2953 Best in Show",
      "100i 2954 Auspicious Red Dog" => "Auspicious Red Dog",
      "100i 2954 Auspicious Red Dragon" => "Auspicious Red Dragon",
      "400i 2954 Auspicious Red Dog" => "Auspicious Red Dog",
      "400i 2954 Auspicious Red Dragon" => "Auspicious Red Dragon",
      "600i 2954 Auspicious Red Dog" => "Auspicious Red Dog",
      "600i 2954 Auspicious Red Dragon" => "Auspicious Red Dragon",
      "X1 2954 Auspicious Red Dog" => "Auspicious Red Dog",
      "X1 2954 Auspicious Red Dragon" => "Auspicious Red Dragon",
      "Scorpius Stinger Black Orange" => "Stinger",
      "Reliant Invictus Blue and Gold" => "Invictus Blue and Gold",
      "Aurora Mk I UEE Distinguished Service" => "UEE Distinguished Service",
      "Aurora Mk I High Roller" => "High Roller",
      "Aurora Mk I False Colors" => "False Colors",
      "Aurora Mk I ArcCorp" => "ArcCorp",
      "Aurora Mk I microTech" => "microTech",
      "Aurora Mk I Crusader" => "Crusader",
      "Aurora Mk I Hurston" => "Hurston",
      "Aurora Mk I ILW Blue and Gold" => "ILW Blue and Gold",
      "Aurora Mk I IceBreak" => "IceBreak",
      "Aurora Mk I Dread Pirate" => "Dread Pirate",
      "Aurora Mk I Record Breaker" => "Record Breaker",
      "Aurora Mk I SXSW15 Commemorative" => "SXSW 2015",
      "Aurora Mk I Pitchfork" => "Operation Pitchfork",
      "Aurora Mk I Exploration" => "Exploration",
      "Aurora Mk I Foundation Festival" => "Foundation Festival",
      "Aurora Mk I Light and Dark Grey" => "Light and Dark Grey",
      "Aurora Mk I Green and Gold" => "Green and Gold",
      "Aurora Mk I Operation Pitchfork" => "Operation Pitchfork",
      "Aurora Electric Blue" => "Electric Blue",
      "Aurora Shocking Blue" => "Shocking Blue",
      "Hercules ArcCorp" => "ArcCorp",
      "Hercules microTech" => "microTech",
      "Hercules Crusader" => "Crusader",
      "Hercules Hurston" => "Hurston",
      "Hercules Timberline" => "Timberline",
      "Hercules Meridian" => "Meridian",
      "Hercules 2951 Best in Show" => "2951 Best in Show",
      "Hercules Sylvan" => "Sylvan",
      "Hercules Dryad" => "Dryad",
      "Hercules Argent" => "Argent",
      "Hercules Cerberus" => "Cerberus",
      "Hercules Frostbite" => "Frostbite",
      "Hercules Draco Gold" => "Draco Gold",
      "Hercules Fortuna" => "Fortuna",
      "Mercury 2951 Best in Show" => "2951 Best in Show",
      "Mercury Meridian" => "Meridian",
      "Mercury Fortuna" => "Fortuna",
      "Mercury 2952 Best in Show" => "2952 Best in Show",
      "Mercury Skyrider" => "Skyrider",
      "Mercury Polar" => "Polar",
      "Mercury Nightrunner" => "Nightrunner",
      "MXC Moonstone" => "Moonstone",
      "MXC Perdition" => "Perdition",
      "MXC Icefront Camo" => "Icefront Camo",
      "MXC Timberwolf Camo" => "Timberwolf Camo",
      "MXC Cadet" => "Cadet",
      "MXC Boreal" => "Boreal",
      "MXC Baracus" => "Baracus",
      "MXC Brushwood" => "Brushwood",
      **RENAMED_PAINTS
    }

    name = paint_map[name] if paint_map[name].present?

    best_in_show = BEST_IN_SHOW.match(name)
    best_in_show ? "#{best_in_show[1] || best_in_show[2]} Best in Show" : name
  end

  # The name a series paint goes by on one model of that series, or nil when
  # the model never had it.
  def self.model_paint_name(model_name, paint_name)
    names = MODEL_PAINT_NAMES.fetch(model_name, {})

    names.key?(paint_name) ? names[paint_name] : paint_name
  end

  private def models_mapping(name)
    self.class.models_mapping(name)
  end

  # The catalogue models an RSI ship name stands for: one, or a whole series.
  def self.models_mapping(name)
    aurora = [
      "Aurora Mk I CL", "Aurora Mk I ES", "Aurora Mk I LN", "Aurora Mk I LX", "Aurora Mk I MR", "Aurora Mk I SE"
    ]
    aurora_mk2 = ["Aurora Mk II"]
    avenger = ["Avenger Stalker", "Avenger Titan", "Avenger Titan Renegade", "Avenger Warlock"]
    connie = [
      "Constellation Mk IV Andromeda", "Constellation Mk IV Aquila", "Constellation Mk IV Phoenix",
      "Constellation Mk IV Taurus"
    ]
    cyclone = ["Cyclone", "Cyclone AA", "Cyclone MT", "Cyclone RC", "Cyclone RN", "Cyclone TR"]
    vanguard = ["Vanguard Warden", "Vanguard Sentinel", "Vanguard Hoplite", "Vanguard Harbinger"]
    freelancer = ["Freelancer", "Freelancer DUR", "Freelancer MAX", "Freelancer MIS"]
    tali = ["Retaliator"]
    hercules = ["C2 Hercules", "M2 Hercules", "A2 Hercules"]
    gladius = ["Gladius", "Gladius Valiant", "Gladius Pirate Edition"]
    series_100 = %w[100i 125a 135c]
    series_600 = ["600i Touring", "600i Explorer", "600i Executive-Edition"]
    cutlass = ["Cutlass Black", "Cutlass Blue", "Cutlass Red", "Cutlass Steel"]
    fury = ["Fury", "Fury MX", "Fury LX"]
    scorpius = ["Scorpius", "Scorpius Antares"]
    hornet_mk1 = [
      "F7C-S Hornet Ghost Mk I", "F7C-R Hornet Tracker Mk I", "F7C-M Super Hornet Heartseeker Mk I",
      "F7C-M Super Hornet Mk I", "F7C Hornet Wildfire Mk I", "F7C Hornet Mk I", "F7A Hornet Mk I"
    ]
    hornet_mk2 = [
      "F7C Hornet Mk II",
      "F7A Hornet Mk II",
      "F7C-M Super Hornet Mk II",
      "F7C-R Hornet Tracker Mk II",
      "F7C-S Hornet Ghost Mk II"
    ]
    mercury = ["Mercury", "Mercury Star Runner"]
    mxc = %w[MTC MDC]
    roc = %w[ROC ROC-DS]
    prospector = ["Prospector"]
    dragonfly = ["Dragonfly Yellowjacket", "Dragonfly Black", "Dragonfly Starkitten Edition"]
    ares = ["Ares Ion", "Ares Inferno"]
    starfarer = ["Starfarer", "Starfarer Gemini"]
    cutter = ["Cutter", "Cutter Scout", "Cutter Rambler"]
    x1 = ["X1", "X1 Velocity", "X1 Force"]
    ironclad = ["Ironclad", "Ironclad Assault"]
    ursa = ["Ursa", "Ursa Medivac", "Ursa Fortuna", "Lynx"]
    mpuv = ["MPUV Cargo", "MPUV Personnel", "MPUV"]
    sabre_raven = ["Sabre Raven", "Sabre Raven EX"]
    sabre = ["Sabre", "Sabre Comet", *sabre_raven, "Sabre Firebird", "Sabre Peregrine"]
    zeus = ["Zeus Mk II MR", "Zeus Mk II CL", "Zeus Mk II ES"]
    terrapin = ["Terrapin", "Terrapin Medic"]
    spirit = ["A1 Spirit", "C1 Spirit", "E1 Spirit"]
    arrow = ["Arrow"]
    lightning = ["F8A Lightning", "F8C Lightning", "F8C Lightning Executive Edition"]
    merlin = ["P-52 Merlin", "P-72 Archimedes"]
    guardian = ["Guardian", "Guardian QI", "Guardian MX"]
    reliant = ["Reliant Kore", "Reliant Mako", "Reliant Sen", "Reliant Tana"]
    idris = ["Idris-P", "Idris-M"]
    atls = ["ATLS", "ATLS GEO", "ATLS GEO IKTI", "ATLS IKTI", "ATLS IKTI Akuma"]
    apollo = ["Apollo Medivac", "Apollo Triage"]
    mtc = ["MTC"]
    mole = ["MOLE"]
    golem = ["Golem", "Golem OX"]
    nox = ["Nox", "Nox Kue"]
    prowler = ["Prowler", "Prowler Utility"]
    pulse = ["Pulse", "Pulse LX"]
    razor = ["Razor", "Razor EX", "Razor LX"]
    storm = ["Storm", "Storm AA"]
    wolf = ["L-21 Wolf", "L-22 Alpha Wolf"]
    hm6 = ["HM6 Auxilia", "HM6 Ballista", "HM6 Centurion", "HM6 Spartan"]

    models_map = {
      "Wolf" => wolf,
      "Golem" => golem,
      "Nox" => nox,
      "Prowler" => prowler,
      "Pulse" => pulse,
      "Razor" => razor,
      "Storm" => storm,
      "Apollo" => apollo,
      "A.T.L.S" => atls,
      "A.T.L.S." => atls,
      "ATLS" => atls,
      "Cutter" => cutter,
      "Syluen" => ["Syulen"],
      "Constellation" => connie,
      "Constellation Mk IV" => connie,
      "Constellation Mk V" => ["Constellation Mk V Centaurus"],
      "2950 Invictus Constellation Blue and Gold" => connie,
      "2950 Invictus Constellation Dark Green" => connie,
      "2950 Invictus Retaliator Midnight Blue and Gold" => tali,
      "Retaliator -Invictus Blue and Gold" => tali,
      "Retaliator Twilight" => tali,
      "Retaliator Grey" => tali,
      "Fury Variants" => fury,
      "Fury" => fury,
      "Ursa" => ursa,
      "MPUV TRACTOR" => mpuv,
      "MPUV Tractor" => mpuv,
      "MPUV" => mpuv,
      "HM6" => hm6,
      "Centurion" => ["HM6 Centurion"],
      "Spartan" => ["HM6 Spartan"],
      "MTC Citizens for Prosperity Liberation" => mtc,
      "MTC Headhunters Reaper" => mtc,
      "MXC" => mxc,
      "MXC Citizens for Prosperity Liberation" => mxc,
      "MXC Headhunters Reaper" => mxc,
      "Spirit Citizens for Prosperity Liberation" => spirit,
      "Spirit Headhunters Reaper" => spirit,
      "Arrow Citizens for Prosperity Liberation" => arrow,
      "Arrow Headhunters Reaper" => arrow,
      "Origin 100 series" => series_100,
      "100 Series Deck the Hull" => series_100,
      "100 Series IceBreak" => series_100,
      "100 Series" => series_100,
      "Origin 100 Series" => series_100,
      "600i" => series_600,
      "Archimedes & Merlin" => merlin,
      "600i BIS 2951" => series_600,
      "MPUV BIS 2951" => ["MPUV Personnel", "MPUV Cargo"],
      "Origin X1 Scarlet" => x1,
      "Mercury" => mercury,
      "Mercury Star Runner BIS 2951" => mercury,
      "Star Runner" => mercury,
      "Star Runner Silver Spark" => mercury,
      "Star Runner Equinox" => mercury,
      "Star Runner Blackguard" => mercury,
      "Freelancer Series" => freelancer,
      "Freelancer" => freelancer,
      "Freelancer - Black" => freelancer,
      "Freelancer - Black Paint" => freelancer,
      "Freelancer - Black Paint " => freelancer,
      "2950 Invictus Freelancer Storm Surge" => freelancer,
      "Anvil Hornet" => hornet_mk1,
      "F7C Hornet Mk I" => hornet_mk1,
      "Hornet Mk I" => hornet_mk1,
      "F7 Hornet Mk I" => hornet_mk1,
      "Hornet Mk I Invictus Blue and Gold" => hornet_mk1,
      "Hornet Mk I - Invictus Blue and Gold" => hornet_mk1,
      "Hornet Mk II" => hornet_mk2,
      "F7 Hornet Mk II" => hornet_mk2,
      "F7A Hornet Mk II" => ["F7A Hornet Mk II"],
      "F7C Hornet Mk II" => hornet_mk2,
      "Mole" => mole,
      "Mole Lovestruck" => mole,
      "MOLE" => mole,
      "MOLE Dolivine" => mole,
      "MOLE Aphorite" => mole,
      "MOLE Hadanite" => mole,
      "ROC Dolivine" => roc,
      "ROC Aphorite" => roc,
      "ROC Hadanite" => roc,
      "Prospector Aphorite" => prospector,
      "Prospector Dolivine" => prospector,
      "Prospector Hadanite" => prospector,
      "Hercules" => hercules,
      "Hercules Starlifter" => hercules,
      "Crusader Hercules" => hercules,
      "Hercules Starlifter BIS 2951" => hercules,
      "Hercules Starlifter Sylvan" => hercules,
      "Hercules Starlifter Argent" => hercules,
      "Hercules Starlifter Dryad" => hercules,
      "Hercules Invictus Blue and Gold" => hercules,
      "Drake Cutlass" => cutlass,
      "Cutlass" => cutlass,
      "Cutlass Black" => ["Cutlass Black", "Cutlass Steel"],
      "Drake Cutlass Ghoulish Green" => cutlass,
      "Spirit" => ["A1 Spirit", "C1 Spirit", "E1 Spirit"],
      "CSV" => ["CSV-SM", "CSV-FM"],
      "Zeus" => zeus,
      "Zeus Mk II" => zeus,
      "Starlancer" => ["Starlancer MAX", "Starlancer TAC", "Starlancer BLD"],
      "Stingray" => ["S-65 Stingray"],
      "Gladius Series" => gladius,
      "Gladius" => gladius,
      "Aegis Gladius" => gladius,
      "Dragonfly" => dragonfly,
      "Drake Dragonfly" => dragonfly,
      "Nomad Deck the Hull" => ["Nomad"],
      "Nomad IceBreak" => ["Nomad"],
      "Avenger" => avenger,
      "Avenger Deck the Hull" => avenger,
      "Avenger IceBreak" => avenger,
      "Avenger Splinter" => avenger,
      "Avenger Olive Green" => avenger,
      "Avenger Series" => avenger,
      "Ares Star Fighter" => ares,
      "Ares" => ares,
      "Crusader Ares" => ares,
      "Crusader Ares Radiance" => ares,
      "Crusader Ares Ember" => ares,
      "Anvil Arrow UEE Unity" => ["Arrow"],
      "Arrow Metallic Grey" => ["Arrow"],
      "Arrow Twilight" => ["Arrow"],
      "Arrow Tan and Green" => ["Arrow"],
      "Arrow Light Green and Grey" => ["Arrow"],
      "RSI Scorpius" => scorpius,
      "Scorpius" => scorpius,
      "Scorpius Blight Green" => scorpius,
      "Scorpius Sunburn White Orange" => scorpius,
      "Scorpius Stormcloud Grey" => scorpius,
      "Khartu-al" => ["Khartu-al"],
      "Cyclone" => cyclone,
      "Tumbril Cyclone" => cyclone,
      "Tumrbil Cyclone" => cyclone,
      "F8C" => lightning,
      "F8C Lightning" => lightning,
      "Aegis Vanguard" => vanguard,
      "Vanguard Series" => vanguard,
      "Vanguard" => vanguard,
      "Terrapin" => terrapin,
      "Terrapin Medic" => terrapin,
      "Mustang" => ["Mustang Omega", "Mustang Gamma", "Mustang Delta", "Mustang Beta", "Mustang Alpha"],
      "2950 Invictus Valkyrie Light Grey" => ["Valkyrie"],
      "2950 Invictus Valkyrie Sage" => ["Valkyrie"],
      "Valkyrie Splinter" => ["Valkyrie"],
      "Starfarer Storm Surge" => starfarer,
      "2950 Invictus Starfarer Light Grey" => starfarer,
      "2950 Invictus Starfarer Black" => starfarer,
      "MISC Reliant" => reliant,
      "Reliant" => reliant,
      "Reliant Invictus Blue and Gold" => reliant,
      "Aurora" => aurora,
      "Aurora Mk I" => aurora,
      "Aurora Mk II" => aurora_mk2,
      "Aurora SXSW 2015" => aurora,
      "Aurora Dread Pirate" => aurora,
      "Aurora UEE Distinguished Service" => aurora,
      "Operation Pitchfork" => aurora,
      "Dread Pirate" => aurora,
      "UEE Distinguished Service" => aurora,
      "2950 Invictus Aurora Blue and Gold" => aurora,
      "2950 Invictus Aurora Light and Dark Grey" => aurora,
      "2950 Invictus Aurora Green and Gold" => aurora,
      "2950 Invictus Auora Green and Gold" => aurora,
      "Pisces" => ["C8 Pisces", "C8X Pisces Expedition", "C8R Pisces"],
      "Anvil Hawk" => ["Hawk"],
      "Tumbril Nova" => ["Nova"],
      "AEGIS Vulcan Hazard Yellow" => ["Vulcan"],
      "AEGIS Vulcan CTR" => ["Vulcan"],
      "X1" => x1,
      "600i 2953 Best in Show" => series_600,
      "Corsair 2953 Best in Show" => ["Corsair"],
      "Vulture 2953 Best in Show" => ["Vulture"],
      "Redeemer 2953 Best in Show" => ["Redeemer"],
      "100i 2954 Auspicious Red Dog" => series_100,
      "100i 2954 Auspicious Red Dragon" => series_100,
      "400i 2954 Auspicious Red Dog" => ["400i"],
      "400i 2954 Auspicious Red Dragon" => ["400i"],
      "600i 2954 Auspicious Red Dog" => series_600,
      "600i 2954 Auspicious Red Dragon" => series_600,
      "X1 2954 Auspicious Red Dog" => x1,
      "X1 2954 Auspicious Red Dragon" => x1,
      "Scorpius Stinger Black Orange" => scorpius,
      "Sabre" => sabre,
      "Sabre Raven" => sabre_raven,
      "Ironclad" => ironclad,
      "C1 Spirit 2954 Best In Show" => spirit,
      "F8C Lightning 2954 Best In Show" => lightning,
      "Guardian" => guardian,
      "Idris" => idris,
      "Aurora Mk I UEE Distinguished Service" => aurora,
      "Aurora Mk I High Roller" => aurora,
      "Aurora Mk I False Colors" => aurora,
      "Aurora Mk I ArcCorp" => aurora,
      "Aurora Mk I microTech" => aurora,
      "Aurora Mk I Crusader" => aurora,
      "Aurora Mk I Hurston" => aurora,
      "Aurora Mk I ILW Blue and Gold" => aurora,
      "Aurora Mk I IceBreak" => aurora,
      "Aurora Mk I Dread Pirate" => aurora,
      "Aurora Mk I Record Breaker" => aurora,
      "Aurora Mk I SXSW15 Commemorative" => aurora,
      "Aurora Mk I Pitchfork" => aurora,
      "Aurora Mk I Exploration" => aurora,
      "Aurora Mk I Foundation Festival" => aurora,
      "Aurora Mk I Light and Dark Grey" => aurora,
      "Aurora Mk I Green and Gold" => aurora,
      "Aurora Mk I Operation Pitchfork" => aurora,
      "Aurora Electric Blue" => aurora,
      "Aurora Shocking Blue" => aurora,
      "Hercules ArcCorp" => hercules,
      "Hercules microTech" => hercules,
      "Hercules Crusader" => hercules,
      "Hercules Hurston" => hercules,
      "Hercules Timberline" => hercules,
      "Hercules Meridian" => hercules,
      "Hercules 2951 Best in Show" => hercules,
      "Hercules Sylvan" => hercules,
      "Hercules Dryad" => hercules,
      "Hercules Argent" => hercules,
      "Hercules Cerberus" => hercules,
      "Hercules Frostbite" => hercules,
      "Hercules Draco Gold" => hercules,
      "Hercules Fortuna" => hercules,
      "Mercury 2951 Best in Show" => mercury,
      "Mercury Meridian" => mercury,
      "Mercury Fortuna" => mercury,
      "Mercury 2952 Best in Show" => mercury,
      "Mercury Skyrider" => mercury,
      "Mercury Polar" => mercury,
      "Mercury Nightrunner" => mercury,
      "MXC Moonstone" => mxc,
      "MXC Perdition" => mxc,
      "MXC Icefront Camo" => mxc,
      "MXC Timberwolf Camo" => mxc,
      "MXC Cadet" => mxc,
      "MXC Boreal" => mxc,
      "MXC Baracus" => mxc,
      "MXC Brushwood" => mxc
    }

    return models_map[name.strip] if models_map[name.strip].present?

    name
  end

  def self.cleanup_name(text)
    text.gsub(/paint|Paint|livery|Livery|skin|Skin/, "").strip
  end
end
