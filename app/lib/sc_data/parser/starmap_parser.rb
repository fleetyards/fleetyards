module ScData
  module Parser
    # Places a reader can open: star systems, planets, moons, stations, cities,
    # outposts and everything else the game's starmap carries a record for.
    #
    # A `StarMapObject`'s `parent` says how the in-game map draws a place, not
    # where it is. Levski hangs off the Nyx star because the map pins it at
    # system level, although it sits inside Delamar; the planets hang off their
    # star while the system record has no children at all. The tag database
    # knows the nesting -- Levski < Delamar < Nyx -- so a record's
    # `locationHierarchyTag` refines the parent where it points further down,
    # and the game's own parent is kept beside it as the map parent.
    class StarmapParser < ScData::Parser::BaseParser
      OVERRIDES_PATH = "config/sc_data/location_overrides.yml"

      STARMAP_PATH = "starmap/pu"

      # Who keeps the law where: a starmap record names its jurisdiction, and a
      # place without one is under its parent's.
      JURISDICTIONS_PATH = "lawsystem/jurisdictions"
      TYPES_FILE = "starmap/starmapobjecttypes.records.xml"

      # What a place's starmap entry says it offers: vehicle services, a clinic,
      # a refinery.
      AMENITY_TYPES_FILE = "starmapamenitytypes/starmapamenitytypes.records.xml"
      TAGS_FILE = "TagDatabase/tagdatabase.tagdatabase.records.xml"
      TEMPLATES_PATH = "missiondata/pu_locations/templates"

      # Written by the exporter from the object containers in `Data.p4k`, which
      # the raw tree does not carry. Exports before it existed have no file.
      LANDING_ZONES_FILE = "derived/landingzones.json"

      # Where each record is placed in its system's object container, in metres
      # from the star. Written by the exporter for the same reason.
      PLACEMENTS_FILE = "derived/starmap.json"

      # The materials the game's starmap draws its bodies with, and the
      # surface texture of each, keyed by the starmap records that use them.
      MATERIALS_FILE = "derived/starmap_materials.json"
      TEXTURES_FOLDER = "starmap_materials"

      # The armistice, trespass and restricted-area entities in the object
      # containers, each hung under the nearest starmap record. Written by the
      # exporter.
      ZONES_FILE = "derived/zones.json"

      # The placement's `size` is a radius only for these: Hurston's is its
      # 1,000 km, the Stanton star's 696,000 km. On a station or an asteroid
      # cluster it measures something else.
      BODY_KINDS = %w[star planet moon].freeze

      # The game's `LandingPadSize` names, onto the sizes a ship is sold in.
      # The game's Small hangar holds an XSmall-sized pad; the size is the one
      # the game calls it, and the pad's box is kept beside it.
      PAD_SIZES = {
        "Tiny" => "extra_extra_small",
        "XSmall" => "extra_small",
        "Small" => "small",
        "Medium" => "medium",
        "Large" => "large",
        "XLarge" => "extra_large"
      }.freeze

      # A city's spaceport is an ATC zone of its own, and the only one whose
      # container is named like this: `lorville_sp_ext`, `a18_sp_ext`.
      SPACEPORT_ZONE = /_sp_ext\z/

      # What the export writes where nobody has named a place yet. 148 of the
      # 2047 records in 4.10.1 resolve to one of these, or to nothing.
      FILLER_NAMES = ["<= UNINITIALIZED =>", "<= PLACEHOLDER =>"].freeze

      # A body's description lists what can be mined, harvested or hunted on
      # it, one section per kind: "Potential Ship Mineables:" and a name per
      # line, some with a note in brackets -- "Janalite (Caves only)". 21
      # bodies in 4.10.1 carry them. They are lifted out as data, and the
      # description keeps the prose.
      #
      # The colon is not always there: Daymar's "Potential Creatures" has none,
      # so a heading counts only with item lines under it.
      RESOURCE_HEADING = /\APotential (?<kind>[A-Za-z ]+):?\z/
      RESOURCE_NOTE = /\s*\((?<note>[^)]*)\)\s*\z/

      # What kind of world a planet or moon is, as its description says it:
      # Crusader is "a low mass gas giant", Nyx III "an ice giant", Delamar "a
      # moon-sized asteroid". A world the text only describes -- Pyro V's
      # swirled atmosphere, ArcCorp's buildings -- is set in the overrides.
      BODY_TYPES = {
        "gas_giant" => /\bgas giant\b/i,
        "ice_giant" => /\bice giant\b/i,
        "asteroid" => /\basteroid\b/i
      }.freeze

      BODY_TYPE_VALUES = (BODY_TYPES.keys + %w[city]).freeze

      # Records that describe how a place is built rather than a place: the
      # template an outpost is cloned from, a barge spawned at Prospect Point,
      # the distress beacon a mission drops at MIC L1.
      NON_PLACE_KEYS = [/_template\z/i, /\Adynamicspawned/i, /\Amission_/i].freeze

      # A record the export names as unfinished: "WIP Refinery_0001".
      WIP_NAME = /\AWIP\b/

      KINDS = {
        "SolarSystem" => "system",
        "Star" => "star",
        "Planet" => "planet",
        "Moon" => "moon",
        "LandingZone" => "city",
        "Manmade" => "station",
        "Manmade_VisibleOnInteraction" => "station",
        "Outpost" => "outpost",
        "Outpost_InvalidQT" => "outpost",
        "Asteroid" => "asteroid",
        "Asteroid_ValidQT" => "asteroid",
        "LagrangePoint" => "asteroid",
        "Anomaly" => "anomaly",
        "JumpPoint" => "jump_point",
        "ManmadeJumpPoint" => "jump_point",
        "PointOfInterest" => "point_of_interest",
        "NavPoint" => "nav_point"
      }.freeze

      # The map icon says what a generic type does not: Levski is a `Manmade`
      # record drawn as a landing zone.
      ICON_KINDS = {"LandingZone" => "city", "Station" => "station", "Outpost" => "outpost"}.freeze

      # Too broad to say where a mission takes place. "Somewhere on Hurston" is
      # what most location templates resolve to, and it is not a link.
      BROAD_KINDS = %w[system star planet moon].freeze

      def self.overrides
        @overrides ||= begin
          path = Rails.root.join(OVERRIDES_PATH)

          path.exist? ? (YAML.safe_load_file(path) || {}) : {}
        end
      end

      def initialize(overrides: nil, **)
        super(**)

        @overrides = overrides
      end

      def overrides
        @overrides ||= self.class.overrides
      end

      # An export without a starmap leaves no places behind, rather than the
      # last parse's: the parsed-tree floor then sees the catalogue missing.
      def all
        clear_once("#{export_path}/#{TEXTURES_FOLDER}")
        parsed = locations

        return clear_once("#{export_path}/locations") if parsed.blank?

        save_items(parsed, folder: "locations", key: :sc_key)
      end

      def locations
        @locations ||= begin
          places = place_records
          place_facilities(places)
          templates = template_owners(places)

          places.values.map do |place|
            serialize(place, places, templates[place[:key]])
          end + template_locations(places)
        end
      end

      # The places the game builds from location templates rather than starmap
      # records: from 5.0 every place on Nyx I. The export places them in three
      # levels -- sectors, clusters in a sector, sites in a cluster -- each
      # under the one above, and the top under its planet.
      #
      # Sectors and clusters are kept where they have a name. A site is kept
      # only where its name is its own: "Remote Location", "Campsite" and
      # "Survey Site" stand for hundreds of sites each and say nothing about
      # any one of them.
      TEMPLATE_CLASSES = %w[BaseLocationTemplate MissionLocationTemplate].freeze
      TEMPLATE_KINDS = {"Sector" => "district", "Cluster" => "district", "Location" => "outpost"}.freeze

      private def template_locations(places)
        templates = starmap_objects.select { |object| TEMPLATE_CLASSES.include?(object["class"]) }
        return [] if templates.empty?

        repeated = templates
          .select { |object| object["locationClass"] == "Location" }
          .map { |object| object["name"] }.compact.tally
          .select { |_name, count| count > 1 }.keys.to_set

        kept = templates.select do |object|
          next false if object["name"].blank? || !TEMPLATE_KINDS.key?(object["locationClass"])

          object["locationClass"] != "Location" || repeated.exclude?(object["name"])
        end

        keys = kept.to_h { |object| [object["id"], template_key(object)] }
        by_ref = places.each_value.with_object({}) do |place, map|
          Array.wrap(place[:refs]).each { |ref| map[ref] = place[:key] }
        end

        kept.filter_map do |object|
          parent_key = template_parent(object, keys, by_ref)
          next if parent_key.nil?

          placed_under = template_parent(object, {}, by_ref)

          {
            sc_key: keys[object["id"]],
            sc_refs: [object["id"]],
            name: object["name"],
            description: nil,
            resources: [],
            kind: TEMPLATE_KINDS[object["locationClass"]],
            body_type: nil,
            game_type: object["locationClass"],
            parent_key:,
            map_parent_key: nil,
            # The system and the law of the record-backed place it hangs from.
            system_key: system_of(placed_under, places),
            **jurisdiction_facts(places[placed_under], places),
            armistice: nil,
            armistice_sphere: nil,
            trespass_areas: nil,
            shown_on_starmap: true,
            shown_with_parent_only: false,
            always_shown: false,
            quantum_travel_destination: false,
            mission_template_refs: [],
            facilities: nil,
            position: object["pos"]&.map(&:to_f),
            radius: nil,
            starmap_texture: nil,
            starmap_elevation: nil,
            starmap_clouds: nil,
            starmap_ground: nil
          }
        end
      end

      # The template's own name in the editor, with the object's id to keep it
      # apart from every other copy of the template.
      private def template_key(object)
        "#{object["template"].presence || "location_template"}@#{object["id"]}"
      end

      # The nearest object above it that is kept, or the record-backed place
      # the hierarchy hangs from: Nyx I for its sectors.
      private def template_parent(object, keys, by_ref)
        seen = Set.new
        current = objects_by_id[object["parent"]]

        while current && seen.add?(current["id"])
          return keys[current["id"]] if keys.key?(current["id"])
          return by_ref[current["record"]] if current["record"].present? && by_ref.key?(current["record"])

          current = objects_by_id[current["parent"]]
        end

        nil
      end

      # The jurisdiction a place is under -- its own, or the nearest one above
      # it -- and whether it keeps any law there.
      private def jurisdiction_facts(place, places)
        seen = Set.new
        current = place

        while current && seen.add?(current[:key])
          ref = current.dig(:record, :jurisdiction)
          jurisdiction = jurisdictions[ref] if ref

          return {jurisdiction: jurisdiction[:name], lawful: lawful?(ref)} if jurisdiction

          current = places[current[:parent]]
        end

        {jurisdiction: nil, lawful: nil}
      end

      # Lawful where the jurisdiction has laws of its own, or defers to a
      # parent that does: the People's Alliance in Nyx keeps the UEE's. Pyro's
      # gangs and Nyx's unclaimed space have none and defer to no one.
      private def lawful?(ref, seen = Set.new)
        jurisdiction = jurisdictions[ref]
        return false if jurisdiction.nil? || !seen.add?(ref)
        return true if jurisdiction[:laws]

        jurisdiction[:defers] && jurisdiction[:parent].present? && lawful?(jurisdiction[:parent], seen)
      end

      private def jurisdictions
        @jurisdictions ||= load_data(JURISDICTIONS_PATH).each_with_object({}) do |item, all|
          values = item[:values]
          next unless values.is_a?(Hash)

          ref = value_or_nil(values["__ref"])
          next if ref.nil?

          all[ref] = {
            name: localize_name(values["name"]),
            parent: value_or_nil(values["parentJurisdiction"]),
            defers: values["respectsParentJurisdictionLaws"] == "1",
            laws: values.dig("infractions", "Infraction").present?
          }
        end
      end

      # Whether the place is an armistice zone as a whole or only in parts,
      # the sphere of a whole-place one, and whether it has areas where being
      # is trespassing.
      #
      # "Whole" means a zone holds the place's own position. A trespass area
      # is a block of a city or a facility's perimeter, never the place.
      #
      # A star, planet or moon has none of them: the zones hung under it belong
      # to sites without a record of their own.
      private def zone_facts(place)
        if zones_by_record.nil? || BROAD_KINDS.include?(place[:kind])
          return {armistice: nil, armistice_sphere: nil, trespass_areas: nil}
        end

        found = Array.wrap(place[:refs]).flat_map { |ref| zones_by_record[ref] || [] }
        armistice = found.select { |zone| armistice_zone?(zone) }
        whole = armistice.select { |zone| truthy?(zone["containsParent"]) }

        {
          armistice: if whole.any?
                       "whole"
                     elsif armistice.any?
                       "partial"
                     end,
          armistice_sphere: armistice_sphere(place, whole),
          trespass_areas: found.any? { |zone| zone["kind"] == "trespass" }
        }
      end

      # An armistice zone counts only where it turns something off: the NPC
      # hangar module on every mining base carries one that turns off nothing.
      # Exports before the `flags` list name the same switches in `params`.
      ARMISTICE_PARAMS = %w[noFPSWeapons noShipWeapons noTractorBeam].freeze

      private def armistice_zone?(zone)
        return false unless zone["kind"] == "armistice"
        return Array.wrap(zone["flags"]).any? if zone.key?("flags")

        ARMISTICE_PARAMS.any? { |flag| truthy?(zone.dig("params", flag)) }
      end

      # The widest sphere of the zones that hold the place, in metres in the
      # system's frame. Its centre is not the place's: Lorville's is 33 km off
      # the city. Only around the copy of the place the map draws, and only a
      # sphere that holds it: a record placed many times has a sphere around
      # each copy.
      private def armistice_sphere(place, zones)
        ref = Array.wrap(place[:refs]).find { |candidate| placements.key?(candidate) }
        return if ref.nil?

        at = placements[ref][:position]

        zones
          .select { |zone| zone["record"] == ref }
          .flat_map { |zone| Array.wrap(zone["areas"]) }
          .select { |area| area.dig("shape", "type") == "Sphere" && area["pos"].is_a?(Array) }
          .map { |area| {position: area["pos"].map(&:to_f), radius: area.dig("shape", "radius").to_f} }
          .select { |sphere| distance(sphere[:position], at) <= sphere[:radius] }
          .max_by { |sphere| sphere[:radius] }
      end

      private def distance(from, to)
        Math.sqrt(from.zip(to).sum { |a, b| (a - b)**2 })
      end

      private def truthy?(value)
        [true, 1, "1", "true"].include?(value)
      end

      # Each zone names the record it hangs under. Nil for an export from
      # before the file existed.
      private def zones_by_record
        return @zones_by_record if defined?(@zones_by_record)

        file = "#{base_path}/#{ZONES_FILE}"
        @zones_by_record = if File.exist?(file)
          Array.wrap(JSON.parse(File.read(file))["zones"]).group_by { |zone| zone["record"] }
        end
      end

      private def starmap_objects
        @starmap_objects ||= begin
          file = "#{base_path}/#{PLACEMENTS_FILE}"
          File.exist?(file) ? Array.wrap(JSON.parse(File.read(file))["objects"]) : []
        end
      end

      private def objects_by_id
        @objects_by_id ||= starmap_objects.index_by { |object| object["id"] }
      end

      private def serialize(place, places, template_refs)
        record = place[:record]

        {
          sc_key: place[:key],
          sc_refs: place[:refs],
          name: place[:name],
          description: place[:description],
          resources: place[:resources] || [],
          kind: place[:kind],
          body_type: body_type_of(place),
          game_type: record&.dig(:type),
          parent_key: place[:parent],
          map_parent_key: (place[:map_parent] if place[:map_parent] != place[:parent]),
          system_key: (system_of(place[:key], places) unless place[:kind] == "system"),
          shown_on_starmap: place[:shown_on_starmap],
          shown_with_parent_only: record ? record[:parent_only] : false,
          always_shown: record ? record[:permanent] : false,
          quantum_travel_destination: record ? record[:quantum_travel] : false,
          amenities: record ? record[:amenities] : [],
          mission_template_refs: template_refs.to_a.sort,
          facilities: place[:facilities],
          position: placement_of(place)&.dig(:position),
          radius: (placement_of(place)&.dig(:radius) if BODY_KINDS.include?(place[:kind])),
          **jurisdiction_facts(place, places),
          **zone_facts(place),
          starmap_texture: (starmap_map(place, surfaces) if BODY_KINDS.include?(place[:kind])),
          starmap_elevation: (starmap_map(place, terrain_maps["elevation"]) if BODY_KINDS.include?(place[:kind])),
          starmap_clouds: (starmap_map(place, terrain_maps["clouds"]) if BODY_KINDS.include?(place[:kind])),
          starmap_ground: (starmap_map(place, terrain_maps["soilColor"]) if BODY_KINDS.include?(place[:kind]))
        }
      end

      # Carried into the parsed tree, as artwork is, so a load attaches it from
      # disk. Two bodies can share one: Pyro V and Ignis do.
      private def starmap_map(place, maps)
        path = Array.wrap(place[:refs]).lazy.filter_map { |ref| maps[ref] }.first
        return if path.blank?

        source = "#{base_path}/derived/#{path}"
        return unless File.file?(source)

        target = "#{export_path}/#{path}"
        FileUtils.mkdir_p(File.dirname(target))
        FileUtils.cp(source, target) unless File.exist?(target)

        path
      end

      # Record ref => surface texture, as a path under `derived/`.
      private def surfaces
        @surfaces ||= starmap_materials["materials"].to_h.each_value.each_with_object({}) do |material, map|
          surface = material.dig("maps", "surface")
          next unless texture_path?(surface)

          Array.wrap(material["records"]).each { |ref| map[ref] ||= surface }
        end
      end

      # Role => record ref => the body's terrain map of that role: its elevation
      # and its cloud cover, from the terrain material its container names, and
      # on a body the newer planet engine paints, its ground colour.
      # Both are a quarter turn round from the surface; the map applies that.
      private def terrain_maps
        @terrain_maps ||= starmap_materials["bodies"].to_h.each_with_object(Hash.new { |hash, key| hash[key] = {} }) do |(ref, body), maps|
          body["maps"].to_h.each do |role, path|
            maps[role][ref] = path if texture_path?(path)
          end
        end
      end

      private def starmap_materials
        @starmap_materials ||= begin
          file = "#{base_path}/#{MATERIALS_FILE}"
          File.exist?(file) ? JSON.parse(File.read(file)) : {}
        end
      end

      # Only ever a file in the textures folder: the manifest is the exporter's,
      # and a path out of it would copy whatever it named.
      private def texture_path?(path)
        path.present? && path.start_with?("#{TEXTURES_FOLDER}/") && !path.include?("..")
      end

      # The first of a place's refs placed exactly once. A record placed
      # several times is a kind of place rather than one: a QV Logistics
      # Station on every Nyx asteroid, the Vision Center in Orison and in New
      # Babbage.
      private def placement_of(place)
        Array.wrap(place[:refs]).lazy.filter_map { |ref| placements[ref] }.first
      end

      private def placements
        @placements ||= begin
          file = "#{base_path}/#{PLACEMENTS_FILE}"

          if File.exist?(file)
            starmap_objects
              .select { |object| object["record"].present? }
              .group_by { |object| object["record"] }
              .filter_map { |ref, objects| [ref, placement(objects.first)] if objects.one? }
              .to_h
          else
            {}
          end
        end
      end

      private def placement(object)
        {position: object["pos"].map(&:to_f), radius: object["size"]&.to_f}
      end

      # Keyed by record key: every later step names places that way, and a
      # merged or synthesised place has no single ref to go by.
      private def place_records
        places = {}

        records.each_value do |record|
          parent_ref = placed_parent(record)
          next if parent_ref == :drop

          places[record[:key]] = {
            key: record[:key],
            refs: [record[:ref]],
            record:,
            name: record[:name],
            description: record[:description],
            resources: record[:resources],
            kind: kind_of(record),
            parent: records[parent_ref]&.dig(:key),
            map_parent: records[record[:parent]]&.dig(:key),
            shown_on_starmap: !record[:hidden]
          }
        end

        place_stars(places)
        place_lagrange(places)
        place_at_keyed_bodies(places)
        place_foreign_systems(places)
        drop_unplaced(places)
        merge_overrides(places)
        fold_into_namesakes(places)
        name_rooms(places)
        show_what_holds_shown_places(places)
        resolve_map_parents(places)

        places
      end

      # `:drop` for a record that does not become a place, the ref of its parent
      # otherwise -- nil for a record at the top.
      #
      # A place under an unnamed one goes with it, unless its own tag says where
      # it belongs: Orison's floating platforms sit under an unnamed cluster
      # record and carry Orison's tag.
      private def placed_parent(record)
        return :drop unless named?(record)

        owner = tag_parent(record)
        owner = nil if owner && blocked?(owner)

        return owner ? owner[:ref] : :drop if blocked?(record)

        return owner[:ref] if owner && owner[:ref] != record[:parent] && ancestor_refs(owner).include?(record[:parent])

        record[:parent]
      end

      private def named?(record)
        named_refs.include?(record[:ref])
      end

      private def named_refs
        @named_refs ||= records.values.select { |record| place_name?(record) }.to_set { |record| record[:ref] }
      end

      private def place_name?(record)
        override = overrides[record[:key]].to_h
        return false if override["skip"]
        return false if NON_PLACE_KEYS.any? { |pattern| pattern.match?(record[:key]) }
        return false if sandbox_original?(record)

        record[:name].present? && !record[:name].match?(WIP_NAME)
      end

      # A hidden `..._Sandbox` base the export also ships a numbered copy of,
      # which is the one the map shows.
      private def sandbox_original?(record)
        record[:hidden] && record[:key].match?(/_sandbox\z/i) && record_keys.include?("#{record[:key]}_001".downcase)
      end

      private def record_keys
        @record_keys ||= records.values.to_set { |record| record[:key].downcase }
      end

      private def blocked?(record)
        ancestor_refs(record).any? { |ref| records[ref] && !named?(records[ref]) }
      end

      private def ancestor_refs(record)
        refs = []
        current = record

        while (parent = records[current[:parent]]) && refs.exclude?(parent[:ref])
          refs << parent[:ref]
          current = parent
        end

        refs
      end

      # The nearest place up the record's tag chain, other than itself.
      private def tag_parent(record)
        tag = record[:tag]
        seen = Set.new

        while tag && seen.add?(tag)
          owner = tag_owner(tag)
          return owner if owner && owner[:ref] != record[:ref]

          tag = tag_parents[tag]
        end

        nil
      end

      # The place a tag stands for. Planets carry no tag of their own while
      # their mining bases carry the planet's (`Stanton1`), so the record keyed
      # like the tag wins first; then the one carrying the tag that is named
      # like it (the floating platforms share "Orison" with Orison); then the
      # topmost of those carrying it, since children reuse their parent's tag.
      private def tag_owner(tag)
        @tag_owners ||= {}
        return @tag_owners[tag] if @tag_owners.key?(tag)

        name = tag_names[tag].to_s.downcase
        carriers = tagged_records[tag].to_a

        keyed = named_by_key[name]
        @tag_owners[tag] = if keyed&.one?
          keyed.first
        elsif (namesakes = carriers.select { |record| record[:name].to_s.downcase == name }).one?
          namesakes.first
        else
          refs = carriers.to_set { |record| record[:ref] }
          tops = carriers.reject { |record| ancestor_refs(record).any? { |ref| refs.include?(ref) } }

          tops.first if tops.one?
        end
      end

      private def tagged_records
        @tagged_records ||= records.values.select { |record| named?(record) && record[:tag] }.group_by { |record| record[:tag] }
      end

      private def named_by_key
        @named_by_key ||= records.values.select { |record| named?(record) }.group_by { |record| record[:key].downcase }
      end

      # The planets hang off the star and the system record has no children,
      # so the star goes inside the system of the same name.
      # The game draws Lagrange points and the rest stops at them under the
      # star, and the tags do not say better: Stanton's points are tagged
      # `ARC_L1 < ARC < LagrangePoints`, and no record is called ARC. The keys
      # do. A point is keyed after its planet -- `Stanton3_L1` is ArcCorp's L1
      # -- and a rest stop after the point, `RR_<code>_L<n>`, with the code the
      # point's own name prefix (HUR, for "HUR L1") or the planet key's initial
      # and number (P2, for `Pyro2`). The star stays the map parent.
      private def place_lagrange(places)
        points = places.values.filter_map do |place|
          match = place[:key].match(/\A(?<planet>[A-Za-z]+\d+)_L(?<number>\d)\z/)
          next unless match && places[match[:planet]]&.dig(:kind) == "planet"

          place[:parent] = match[:planet]
          place[:kind] = "station"
          {key: place[:key], planet: match[:planet], number: match[:number], prefix: place[:name].to_s.split.first}
        end

        places.each_value do |place|
          match = place[:key].match(/\ARR_(?<code>[A-Za-z0-9]+)_L(?<number>\d)\z/)
          next unless match

          point = points.find do |candidate|
            candidate[:number] == match[:number] &&
              [candidate[:prefix], "#{candidate[:planet][0]}#{candidate[:planet][/\d+\z/]}"].include?(match[:code])
          end

          place[:parent] = point[:key] if point
        end
      end

      # Untagged and drawn under the star, with where it is only in its key.
      # Wikelo's Dasi Station is `TheCollectorAsteroid_Stanton1`, at Hurston.
      # A key with a letter on another's goes inside it, the way `Stanton1a` is
      # Hurston's first moon: the hangars `..._Executive_001a` to `c` are in
      # the asteroid base `..._Executive_001`. The star stays the map parent.
      private def place_at_keyed_bodies(places)
        places.each_value do |place|
          star = places[place[:parent]]
          next unless star&.dig(:kind) == "star"

          body = places[place[:key][/_([A-Za-z]+\d+[a-z]?)\z/, 1]]
          body = nil unless body && orbits?(places, body, star)
          body ||= places[place[:key][/\A(.+\d)[a-z]\z/, 1]]&.then { |base| base if base[:parent] == star[:key] }

          place[:parent] = body[:key] if body
        end
      end

      # A planet of this star, or a moon of one of its planets: by then moons
      # already sit under their planet, so a moon is never the star's child.
      private def orbits?(places, body, star)
        case body[:kind]
        when "planet" then body[:parent] == star[:key]
        when "moon" then places[body[:parent]]&.dig(:parent) == star[:key]
        else false
        end
      end

      # The map hides a Lagrange point and draws the rest stop at it, so the
      # point is on the map wherever something inside it is.
      private def show_what_holds_shown_places(places)
        places.values.select { |place| place[:shown_on_starmap] }.each do |place|
          seen = Set.new

          while (parent = places[place[:parent]]) && seen.add?(parent[:key]) && !parent[:shown_on_starmap]
            parent[:shown_on_starmap] = true
            place = parent
          end
        end
      end

      private def place_stars(places)
        places.each_value do |place|
          next unless place[:kind] == "star" && place[:parent].nil?

          system_key = place[:key].sub(/Star\z/, "SolarSystem")
          place[:parent] = system_key if places[system_key]
        end
      end

      # A record keyed after a system that is not the one it sits in. Green --
      # `Ellis3`, Ellis III -- hangs off the Stanton star; the export has no
      # record for Ellis, so the system is built from its translation.
      private def place_foreign_systems(places)
        places.values.each do |place|
          prefix = place[:key][/\A([A-Za-z]+)\d/, 1]
          next if prefix.nil?

          system_key = "#{prefix}SolarSystem"
          next if system_of(place[:key], places) == system_key

          system_name = localize(prefix)
          next unless system_name.to_s.end_with?(" System")

          places[system_key] ||= {
            key: system_key,
            refs: [],
            record: nil,
            name: system_name,
            description: translate("@#{prefix}_Desc"),
            kind: "system",
            parent: nil,
            map_parent: nil,
            shown_on_starmap: false
          }

          place[:parent] = system_key
        end
      end

      # Mission markers the game places at run time hang under no system --
      # Quantum Beacon, Distress Beacon, Salvage.
      private def drop_unplaced(places)
        places.delete_if do |key, _place|
          root = root_of(key, places)

          places[root].nil? || places[root][:kind] != "system"
        end
      end

      private def merge_overrides(places)
        overrides.each do |key, override|
          next unless places[key]

          Array.wrap(override.to_h["merge"]).each { |copy| absorb(places, copy, into: key) }
        end
      end

      # A record named like the place it sits in is a label inside it: "Vision
      # Center" under Vision Center under Orison.
      private def fold_into_namesakes(places)
        loop do
          key, place = places.find { |_key, candidate| (parent = places[candidate[:parent]]) && parent[:name] == candidate[:name] }
          break if key.nil?

          absorb(places, key, into: place[:parent])
        end
      end

      private def absorb(places, key, into:)
        copy = places.delete(key)
        return if copy.nil?

        target = places[into]
        target[:refs] |= copy[:refs]
        target[:shown_on_starmap] ||= copy[:shown_on_starmap]

        places.each_value { |place| place[:parent] = into if place[:parent] == key }

        (@absorbed ||= {})[key] = into
      end

      # Up the game's own parent chain to the nearest place that was kept.
      private def resolve_map_parents(places)
        places.each_value do |place|
          key = place[:map_parent]
          seen = Set.new

          while key && !places[key] && seen.add?(key)
            key = @absorbed&.dig(key) || records_by_key[key]&.then { |record| records[record[:parent]]&.dig(:key) }
          end

          place[:map_parent] = key
        end
      end

      private def records_by_key
        @records_by_key ||= records.values.index_by { |record| record[:key] }
      end

      private def root_of(key, places)
        seen = Set.new

        key = places[key][:parent] while places[key]&.dig(:parent) && seen.add?(key)

        key
      end

      private def system_of(key, places)
        root = root_of(key, places)

        root if places[root]&.dig(:kind) == "system"
      end

      private def body_type_of(place)
        return unless %w[planet moon].include?(place[:kind])

        override = overrides[place[:key]].to_h["body_type"]
        return override if BODY_TYPE_VALUES.include?(override)

        BODY_TYPES.find { |_type, pattern| pattern.match?(place[:description].to_s) }&.first
      end

      # The game types a room inside a station or city as an `Outpost`, the same
      # as a base on a moon: the Everus Harbor clinic, Orison's platforms. Inside
      # one it is a clinic where the name or key says so -- the four city
      # hospitals are keyed `Hospital_...`, and "Maria Pure of Heart" names no
      # clinic -- and a district otherwise.
      CLINIC_NAME = /\b(clinic|hospital|medical)\b|\brx\b/i
      CLINIC_KEY = /\A(hospital|clinic)_|_clinic\z/i
      SETTLED_KINDS = %w[station city].freeze

      private def name_rooms(places)
        places.each_value do |place|
          next unless place[:kind] == "outpost" && SETTLED_KINDS.include?(places[place[:parent]]&.dig(:kind))

          clinic = CLINIC_NAME.match?(place[:name].to_s) || CLINIC_KEY.match?(place[:key])
          place[:kind] = clinic ? "clinic" : "district"
        end
      end

      private def kind_of(record)
        return "jump_point" if record[:key].start_with?("JumpPoint_")

        ICON_KINDS[record[:icon]] || KINDS[record[:type]] || "other"
      end

      # What a pilot can land in or dock at, counted per place. The game has no
      # record for a city's spaceport, so one is made from the spaceport's zone,
      # and the city keeps what lies outside it.
      #
      # Joined by ref: a merged place's key may no longer be the record's, while
      # every ref it absorbed stays with it.
      private def place_facilities(places)
        by_ref = places.each_value.with_object({}) do |place, all|
          place[:refs].each { |ref| all[ref] = place[:key] }
        end

        landing_zones.each do |entry|
          key = by_ref[entry["starmapRef"]] || resolve_key(entry["starmapRecord"].presence, places)

          if key.nil?
            Rails.logger.warn("starmap: no place for landing zone #{entry["name"].inspect} (#{entry["container"]})")
            next
          end

          place = places[key]
          zones = Array.wrap(entry["zones"])
          port = zones.find { |zone| zone["container"].to_s.match?(SPACEPORT_ZONE) } if place[:kind] == "city"

          if port
            add_facilities(spaceport_for(places, place), [port])
            add_facilities(place, zones - [port])
          else
            add_facilities(place, zones.presence || [entry])
          end
        end
      end

      private def spaceport_for(places, city)
        key = "#{city[:key]}_Spaceport"

        places[key] ||= {
          key:,
          refs: [],
          record: nil,
          name: overrides[key].to_h["name"] || "#{city[:name]} Spaceport",
          description: nil,
          kind: "spaceport",
          parent: city[:key],
          map_parent: city[:key],
          shown_on_starmap: false
        }
      end

      # Two entries can land on one place -- copies the starmap merged -- so
      # each adds to what the place already has.
      private def add_facilities(place, zones)
        current = place[:facilities] || {hangars: [], landing_pads: [], vehicle_pads: [], docking_tubes: 0}

        zones.each do |zone|
          Array.wrap(zone["hangars"]).each do |hangar|
            entry = facility_entry(hangar, hangar["padDimensions"])
            current[:hangars] << entry.merge(door: hangar["door"]) if entry
          end

          Array.wrap(zone["pads"]).each do |pad|
            entry = facility_entry(pad, pad["dimensions"])
            next if entry.nil?

            list = pad["groundVehiclesOnly"] ? current[:vehicle_pads] : current[:landing_pads]
            list << entry.merge(atc_assigned: pad["atcAssigned"] || false)
          end

          current[:docking_tubes] += zone["dockingTubes"].to_i
        end

        place[:facilities] = summed(current)
      end

      # Dimensions as the exporter writes them, across by along by up.
      private def facility_entry(item, dimensions)
        size = PAD_SIZES[item["size"]]

        if size.nil?
          Rails.logger.warn("starmap: unknown landing pad size #{item["size"].inspect}")
          return
        end

        beam, length, height = Array.wrap(dimensions)

        {size:, count: item["count"].to_i, length:, beam:, height:}
      end

      private def summed(facilities)
        lists = %i[hangars landing_pads vehicle_pads].to_h do |kind|
          entries = facilities[kind]
            .group_by { |entry| entry.except(:count) }
            .map { |entry, group| entry.merge(count: group.sum { |item| item[:count] }) }
            .reject { |entry| entry[:count].zero? }
            .sort_by { |entry| [-PAD_SIZES.values.index(entry[:size]), entry[:door].to_s, entry[:length].to_f, entry[:beam].to_f] }

          [kind, entries]
        end

        return if lists.values.all?(&:empty?) && facilities[:docking_tubes].zero?

        lists.merge(docking_tubes: facilities[:docking_tubes])
      end

      private def landing_zones
        file = "#{base_path}/#{LANDING_ZONES_FILE}"
        return [] unless File.exist?(file)

        Array.wrap(JSON.parse(File.read(file))["locations"])
      end

      # Each mission location template links to the place its most specific
      # location tag stands for, and only when that place is specific -- not a
      # whole star, planet or moon.
      private def template_owners(places)
        owners = Hash.new { |all, key| all[key] = Set.new }

        templates.each do |template|
          tag = template[:tags].select { |id| tag_owner(id) }.max_by { |id| tag_depth(id) }
          next if tag.nil?

          key = resolve_key(tag_owner(tag)[:key], places)
          next if key.nil? || BROAD_KINDS.include?(places[key][:kind])

          owners[key] << template[:ref]
        end

        owners
      end

      private def resolve_key(key, places)
        seen = Set.new

        key = @absorbed[key] while key && !places[key] && @absorbed&.key?(key) && seen.add?(key)

        key if places[key]
      end

      private def tag_depth(tag)
        depth = 0
        seen = Set.new

        depth += 1 while (tag = tag_parents[tag]) && seen.add?(tag)

        depth
      end

      private def records
        @records ||= load_data(STARMAP_PATH).each_with_object({}) do |item, all|
          values = item[:values]
          next unless values.is_a?(Hash)

          ref = value_or_nil(values["__ref"])
          next if ref.nil?

          type = object_types[values["type"]].to_h
          override = overrides[item[:key]].to_h

          all[ref] = {
            key: item[:key],
            ref:,
            name: override["name"] || place_name(values["name"]),
            description: description_text(values["description"]).presence || override["description"],
            resources: description_resources(values["description"]),
            type: type[:name],
            icon: values["navIcon"],
            parent: value_or_nil(values["parent"]),
            tag: value_or_nil(values["locationHierarchyTag"]),
            hidden: values["hideInStarmap"] == "1",
            parent_only: values["onlyShowWhenParentSelected"] == "1",
            permanent: values["overridePermanent"] == "True",
            quantum_travel: type[:quantum_travel] || false,
            jurisdiction: value_or_nil(values["jurisdiction"]),
            amenities: amenities_of(values)
          }
        end
      end

      # Trimmed of any whitespace, not only ASCII: Magda's name in 4.10.1 ends
      # in a non-breaking space, which `strip` leaves alone.
      private def place_name(key)
        name = localize_name(key)&.gsub(/\A[[:space:]]+|[[:space:]]+\z/, "")

        name.presence unless FILLER_NAMES.include?(name)
      end

      private def place_description(key)
        description = translate(key)

        description.presence unless FILLER_NAMES.include?(description)
      end

      private def description_sections(key)
        text = place_description(key)
        return [] if text.nil?

        # The export writes line breaks as a literal backslash-n.
        text.gsub("\\n", "\n").split(/\n\s*\n/).map { |block| block.strip.lines.map(&:strip) }
      end

      private def description_text(key)
        prose = description_sections(key).reject { |lines| resource_section?(lines) }
        return if prose.empty?

        prose.map { |lines| lines.join("\\n") }.join("\\n\\n")
      end

      private def resource_section?(lines)
        lines.size > 1 && lines.first.to_s.match?(RESOURCE_HEADING)
      end

      private def description_resources(key)
        description_sections(key).filter_map do |lines|
          next unless resource_section?(lines)

          match = lines.first.match(RESOURCE_HEADING)

          items = lines.drop(1).reject(&:empty?).map do |line|
            note = line.match(RESOURCE_NOTE)

            {name: line.sub(RESOURCE_NOTE, ""), note: note && note[:note]}
          end

          {kind: match[:kind].parameterize(separator: "_"), items:} if items.any?
        end
      end

      private def amenities_of(values)
        Array.wrap(values.dig("amenities", "Reference"))
          .filter_map { |reference| amenity_types[value_or_nil(reference["value"])] if reference.is_a?(Hash) }
          .uniq
          .sort_by { |amenity| ::Location::AMENITIES.index(amenity) }
      end

      # Each amenity by the name the game gives it. One the app does not know is
      # left out, and logged, until it is given a place in `Location::AMENITIES`.
      private def amenity_types
        @amenity_types ||= records_in(AMENITY_TYPES_FILE).each_with_object({}) do |(key, values), all|
          next unless key.start_with?("StarMapAmenityTypeEntry.") && values.is_a?(Hash)

          amenity = values["name"].to_s.parameterize(separator: "_")

          if ::Location::AMENITIES.include?(amenity)
            all[values["__ref"]] = amenity
          else
            Rails.logger.warn("starmap: unknown amenity #{values["name"].inspect}")
          end
        end
      end

      private def object_types
        @object_types ||= records_in(TYPES_FILE).each_with_object({}) do |(key, values), all|
          next unless key.start_with?("StarMapObjectType.") && values.is_a?(Hash)

          all[values["__ref"]] = {
            name: values["name"],
            quantum_travel: values["validQuantumTravelDestination"] == "1"
          }
        end
      end

      private def templates
        @templates ||= load_data(TEMPLATES_PATH).filter_map do |item|
          values = item[:values]
          next unless values.is_a?(Hash)

          data = values["locationData"].to_h
          next if data["disabled"] == "1"

          ref = value_or_nil(values["__ref"])
          next if ref.nil?

          tags = Array.wrap(data.dig("generalTags", "tags", "Reference")).filter_map do |reference|
            value_or_nil(reference["value"]) if reference.is_a?(Hash)
          end

          {ref:, tags:}
        end
      end

      private def tag_names
        tag_tree
        @tag_names
      end

      private def tag_parents
        tag_tree
        @tag_parents
      end

      private def tag_tree
        return if @tag_names

        @tag_names = {}
        @tag_parents = {}

        records_in(TAGS_FILE).each do |key, value|
          next unless key.start_with?("Tag.")

          Array.wrap(value).each do |tag|
            next unless tag.is_a?(Hash)

            @tag_names[tag["__ref"]] = tag["tagName"]

            Array.wrap(tag.dig("children", "Reference")).each do |child|
              @tag_parents[child["value"]] = tag["__ref"] if child.is_a?(Hash)
            end
          end
        end
      end

      # A file of many records under one `<Records>` root, keyed by element name.
      private def records_in(path)
        file = "#{import_path}/#{path}"
        return {} unless File.exist?(file)

        Hash.from_xml(File.read(file)).values.first.to_h
      end
    end
  end
end
