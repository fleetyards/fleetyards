module ScData
  module Parser
    class ItemsParser < ScData::Parser::BaseParser
      include ScData::Parser::MiningModifiers

      # The game's medical bed tiers, best first: a Hospital bed treats and
      # respawns where an Ambulance bed only stabilises.
      MEDICAL_BED_TIERS = {"Hospital" => 1, "Clinic" => 2, "Ambulance" => 3}.freeze

      AMMO_DAMAGE_TYPES = {
        physical: "DamagePhysical",
        energy: "DamageEnergy",
        distortion: "DamageDistortion",
        thermal: "DamageThermal",
        biochemical: "DamageBiochemical",
        stun: "DamageStun"
      }.freeze

      # Distortion guns and rocket pods deal their damage through the blast and
      # give the impact none, or a trace like 0.000245. Where the impact is real,
      # the blast stays out: armor deflects each on its own, so their sum would
      # pierce where neither does.
      TOKEN_DAMAGE = 1

      def all
        load_weapon_records
        load_cargogrids
        load_items
      end

      def load_cargogrids
        cargogrids = load_data("inventorycontainers/{cargogrid,ships,groundvehicles}").filter_map do |item|
          parse_inventory(item[:key], item[:values])
        end

        save_items(cargogrids, folder: "items", prefix: "inventory")
      end

      def load_items
        doors = load_data("entities/scitem/doors").filter_map do |item|
          parse_item(item[:key], item[:values], "doors")
        end

        save_items(doors, folder: "items")

        categories.each do |category|
          items = load_data("entities/scitem/{ships,vehicles}/#{category}").filter_map do |item|
            parse_item(item[:key], item[:values], category)
          end

          items.each { |item| save_icon(item[:icon]) }

          save_items(items, folder: "items")
        end

        save_items(door_guns, folder: "items")

        # Refuel booms: arms live under scitem/ships/dockingport, nozzles under
        # scitem/ships/fuelnozzle -- and at entities/ root up to 4.9.0, which is still
        # where a PTU branch behind that move keeps them. Both are referenced by ships'
        # refuel hardpoint chains but aren't captured by the ships/<category> scan above.
        refuel_files = Dir.glob([
          "#{import_path}/entities/fuel_nozzle_*.xml",
          "#{import_path}/entities/scitem/ships/fuelnozzle/fuel_nozzle_*.xml",
          "#{import_path}/entities/scitem/ships/dockingport/dockingtube_refuelnozzle*.xml"
        ])
        refuel_items = refuel_files.filter_map do |file|
          data = Hash.from_xml(File.read(file))
          key = data.keys.first.split(".").last
          parse_item(key, data.values.first, "refuel_boom")
        end
        save_items(refuel_items, folder: "items")
      end

      DOOR_GUN_MOUNT_NAME = "Gun Mount"

      # The guns a crew member fires out of a ship's doors, and their mounts.
      # Only the mounts made for a ship: the folder also holds generic ones the
      # game places on the ground.
      private def door_guns
        mounts = load_data("entities/scitem/weaponmounts").filter_map do |item|
          mount = parse_item(item[:key], item[:values], "turret")
          next if mount.nil? || mount[:type] != "WeaponMount" || mount[:required_tags].blank?

          door_gun_mount(mount)
        end

        fitted = mounts.flat_map { |mount| mount[:default_loadout].pluck(:key) }.compact.map(&:downcase)
        guns = load_data("entities/scitem/weapons/weapon_mounted").filter_map do |item|
          parse_item(item[:key], item[:values], "weapons") if fitted.include?(item[:key].downcase)
        end

        mounts + guns
      end

      # Its other ports hold the ammo box and a controller.
      private def door_gun_mount(mount)
        mount.merge(
          name: mount[:name] || DOOR_GUN_MOUNT_NAME,
          loadout: Array(mount[:loadout]).select { |port| port[:name] == "weapon" },
          default_loadout: Array(mount[:default_loadout]).select { |entry| entry[:name] == "weapon" },
          type_data: {control: "manned"}
        )
      end

      # A paint names no artwork of its own. What it points at through
      # `manufacturer_ref` is usually not a manufacturer but a record under
      # scitemmanufacturer/paintcolorlogos whose only job is to name the colour
      # swatch, so for a paint that logo is the icon. Only for a paint: a real
      # manufacturer's logo is a picture of the maker, not of the item.
      #
      # Looked up only among those swatch records, because a couple of hundred
      # paints point at a shipbuilder instead -- the base liveries and the
      # templates -- and Origin's logo is not what any of them look like. Those
      # come out without an icon, which is the honest answer.
      private def paint_icon(item)
        return unless item[:category] == "paints"

        paint_logos[item[:manufacturer_ref]]
      end

      # How many fuses a relay holds, and the health of the one it comes with.
      private def extract_relay_fuses(item)
        slots = Array(item[:loadout]).count { |port| port[:sub_types].to_h.values.flatten.include?("Fuse") }
        return if slots.zero?

        health = Array(item[:default_loadout]).filter_map { |entry| fuse_health[entry[:ref]] }.first

        {slots:, health:}.compact
      end

      private def fuse_health
        @fuse_health ||= Dir.glob("#{import_path}/entities/scitem/ships/subitem/fuses/*.xml").filter_map { |file|
          values = Hash.from_xml(File.read(file)).values.first
          health = values.dig("Components", "SHealthComponentParams", "Health")

          [values["__ref"], health.to_f] if health.present?
        }.to_h
      end

      # The box an item is held in when it is put on a cargo grid, in metres.
      private def cargo_dimensions(attach_def)
        min, max = attach_def.values_at("inventoryOccupancyLocalBoundsMin", "inventoryOccupancyLocalBoundsMax")
        return unless min && max

        sides = %w[x y z].index_with { |axis| (max[axis].to_f - min[axis].to_f).round(3) }

        sides if sides.values.all?(&:positive?)
      end

      # What the game stands an item in on a cargo grid, by its geometry's name.
      private def cargo_frame(values)
        path = values.dig("StaticEntityClassData", "CargoGridOccupantProperties", "GeometryAddedWhenOnGrid", "path")

        File.basename(path.tr("\\", "/"), ".*").downcase if path.present?
      end

      # The medical beds in the rooms a module brings, by tier, and how many of
      # them a player can respawn at. Keyed by the module's record name.
      private def module_medical_beds(key)
        rooms = ship_room_items[key.to_s.downcase]
        return if rooms.blank?

        tiers = Hash.new(0)
        rooms.each { |room| room["medbedTiers"]&.each { |name, beds| tiers[name] += beds.to_i } }
        respawn_beds = rooms.sum { |room| room["medbedRespawn"].to_i }
        return if tiers.empty? && respawn_beds.zero?

        {
          tiers: tiers.map { |name, beds| {tier: MEDICAL_BED_TIERS[name], name:, beds:} }
            .sort_by { |tier| tier[:tier] || MEDICAL_BED_TIERS.size + 1 },
          respawn_beds:
        }
      end

      private def ship_room_items
        @ship_room_items ||= ::ScData::Parser::ShipInteriors.read_rooms(base_path, "items")
      end

      # How a ship flies through a jump tunnel lives in a record of its own the
      # drive only points at: the speed it drops to on leaving the tunnel and
      # the top speed it can hold inside it.
      private def jump_drive_flight(ref)
        tuning = jump_drive_flight_tunings[ref]
        return {} if tuning.blank?

        {
          exit_speed: tuning["exitRecoverySpeed"]&.to_f,
          max_tunnel_speed: tuning.dig("linear", "maxSpeed")&.to_f,
          respool_time: tuning["respoolTime"]&.to_f
        }
      end

      private def jump_drive_flight_tunings
        @jump_drive_flight_tunings ||= Dir.glob("#{import_path}/entities/scitem/ships/jumpdrive/jumpdriveflighttuning/*.xml").filter_map { |file|
          values = Hash.from_xml(File.read(file)).values.first
          ref = value_or_nil(values["__ref"])

          [ref, values] if ref.present?
        }.to_h
      end

      private def paint_logos
        @paint_logos ||= Dir.glob("#{import_path}/scitemmanufacturer/paintcolorlogos/*.xml").filter_map { |file|
          values = Hash.from_xml(File.read(file)).values.first
          ref = value_or_nil(values["__ref"])
          logo = value_or_nil(values["Logo"])

          next if ref.blank? || logo.blank?

          # Downcased to match how every other catalogue records an icon path.
          [ref, logo.downcase]
        }.to_h
      end

      private def ordnance_damage(explosion)
        damage = explosion&.dig("damage")
        return unless damage.is_a?(Hash)

        damage_info = damage["DamageInfo"] || damage
        return unless damage_info.is_a?(Hash)

        {
          physical: damage_info["DamagePhysical"]&.to_f,
          energy: damage_info["DamageEnergy"]&.to_f,
          distortion: damage_info["DamageDistortion"]&.to_f,
          thermal: damage_info["DamageThermal"]&.to_f,
          biochemical: damage_info["DamageBiochemical"]&.to_f,
          stun: damage_info["DamageStun"]&.to_f
        }.compact.presence
      end

      # What missiles and bombs share once released: how long before the
      # warhead arms, how close to the ship that fired it it may go off, and how
      # wide the blast reaches.
      private def ordnance_fuse(ordnance, explosion)
        {
          arm_time: ordnance["armTime"]&.to_f,
          safety_distance: ordnance["explosionSafetyDistance"]&.to_f,
          blast_radius_min: explosion&.dig("minRadius")&.to_f,
          blast_radius_max: explosion&.dig("maxRadius")&.to_f
        }
      end

      private def flag_or_nil(value)
        return if value.nil?

        value.to_s == "1"
      end

      private def categories
        %w[
          armor batteries computers missile_racks bombcompartments cooler module powerplant
          quantumdrive quantumenforcementdevice shieldgenerator turret utility weapon_mounts weapons
          lifesupport thrusters radar scanners fueltanks fuel_intakes countermeasures seat relay
          salvagemunching salvagefillerstation selfdestruct paints controller cargogrid jumpdrive
        ]
      end

      # Body kits are swappable Module parts that change only a ship's looks.
      # Their records carry no marker of their own, but CIG names them all
      # `MODU_<manufacturer>_<ship>_Cosmetic_…` in the localization keys, and
      # those keys are the only thing setting them apart from real modules.
      private def bodykit?(values)
        values.dig("Components", "SAttachableComponentParams", "AttachDef", "Localization", "Name")
          .to_s.match?(/_Cosmetic_/i)
      end

      private def parse_item(key, values, category)
        return unless values.dig("Components").present?
        # The key filter is there for cameras, lights and screens fitted into a
        # hull. A livery's key names its colours, and "light" is one of them:
        # the light grey liveries were dropped as though they were lamps.
        return if category != "paints" && blacklisted_item_key?(key)

        type = value_or_nil(values.dig("Components", "SAttachableComponentParams", "AttachDef", "Type"))

        # The module/ directory contains both real swap modules and cosmetic
        # attached parts (elevators, skylights, emergency lights, nacelles).
        # Only AttachDef Type == "Module" entries are user-swappable; drop the
        # rest down to :unknown so they don't surface as module slots.
        category = "unknown" if category == "module" && type != "Module"
        # The PELICAN's cargo bed and the RAPTOR's rubbish pod are swappable
        # modules CIG keeps under cargogrid/; filed by folder, their slot was
        # a cargo grid and nothing could be fitted or shown in it.
        category = "module" if category == "cargogrid" && type == "Module"
        category = "bodykit" if category == "module" && bodykit?(values)

        # Split here for the two readers below that want the list; the stored
        # field normalizes the raw value itself. Handing this array to
        # `normalize_tags` is what broke it: that helper starts with `to_s`, so
        # an array arrived as its own inspect output and came back as the single
        # string `["$flightReady"]` rather than the tag it holds.
        tags = values.dig("Components", "SAttachableComponentParams", "AttachDef", "Tags").to_s.split

        item = {
          key:,
          ref: value_or_nil(values.dig("__ref")),
          category: category,
          type: type,
          tags: normalize_tags(values.dig("Components", "SAttachableComponentParams", "AttachDef", "Tags")),
          required_tags: normalize_tags(values.dig("Components", "SAttachableComponentParams", "AttachDef", "RequiredTags")),
          sub_type: value_or_nil(values.dig("Components", "SAttachableComponentParams", "AttachDef", "SubType")),
          size: values.dig("Components", "SAttachableComponentParams", "AttachDef", "Size"),
          grade: values.dig("Components", "SAttachableComponentParams", "AttachDef", "Grade"),
          manufacturer_ref: value_or_nil(values.dig("Components", "SAttachableComponentParams", "AttachDef", "Manufacturer")),
          name: value_or_nil(localize_name(values.dig("Components", "SAttachableComponentParams", "AttachDef", "Localization", "Name"))),
          short_name: value_or_nil(localize_name(values.dig("Components", "SAttachableComponentParams", "AttachDef", "Localization", "ShortName"))),
          description: value_or_nil(translate(values.dig("Components", "SAttachableComponentParams", "AttachDef", "Localization", "Description"))),
          inventory_consumption: {
            micro_scu: values.dig("Components", "SAttachableComponentParams", "AttachDef", "inventoryOccupancyVolume", "SMicroCargoUnit", "microSCU").to_f,
            dimensions: {
              x: values.dig("Components", "SAttachableComponentParams", "AttachDef", "inventoryOccupancyDimensions", "x").to_f,
              y: values.dig("Components", "SAttachableComponentParams", "AttachDef", "inventoryOccupancyDimensions", "y").to_f,
              z: values.dig("Components", "SAttachableComponentParams", "AttachDef", "inventoryOccupancyDimensions", "z").to_f
            }
          },
          cargo_dimensions: cargo_dimensions(values.dig("Components", "SAttachableComponentParams", "AttachDef") || {}),
          cargo_frame: cargo_frame(values)
        }

        icon = paint_icon(item)
        item[:icon] = icon if icon.present?

        loadout = extract_item_loadout(values)
        item[:loadout] = loadout if loadout.present?

        if category == "module"
          medical_beds = module_medical_beds(key)
          item[:medical_beds] = medical_beds if medical_beds.present?
        end

        if values.dig("Components", "SEntityComponentDefaultLoadoutParams")
          default_loadout = extract_item_default_loadout(values.dig("Components", "SEntityComponentDefaultLoadoutParams"))
          item[:default_loadout] = default_loadout if default_loadout.present?
        end

        if values.dig("Components", "SInventoryParams")
          capacity = values.dig("Components", "SInventoryParams", "capacity")
          storage = if capacity.dig("SStandardCargoUnit").present?
            capacity.dig("SStandardCargoUnit", "standardCargoUnits").to_f
          elsif capacity.dig("SMicroCargoUnit").present?
            capacity.dig("SMicroCargoUnit", "microSCU").to_f**-6
          elsif capacity.dig("SCentiCargoUnit").present?
            capacity.dig("SCentiCargoUnit", "centiSCU").to_f**-2
          end

          if storage.present?
            item[:storage] = {
              storage:
            }
          end
        end

        durability = extract_durability(values["Components"] || {})
        item[:durability] = durability if durability.present?

        temperature = extract_temperature(values)
        item[:temperature] = temperature if temperature.present?

        misfire = extract_misfire(values)
        item[:misfire] = misfire if misfire.present?

        if values.dig("Components", "SCItemInventoryContainerComponentParams")
          item[:inventory_ref] = values.dig("Components", "SCItemInventoryContainerComponentParams", "containerParams")
        end

        if values.dig("Components", "SAmmoContainerComponentParams")
          item[:ammunition] = {
            max_ammo_count: values.dig("Components", "SAmmoContainerComponentParams", "maxAmmoCount").to_f,
            initial_ammo_count: values.dig("Components", "SAmmoContainerComponentParams", "initialAmmoCount").to_f,
            max_restock_count: values.dig("Components", "SAmmoContainerComponentParams", "maxRestockCount").to_f
          }
        end

        if values.dig("Components", "EntityComponentPowerConnection")
          item[:power_connection] = {
            power_base: values.dig("Components", "EntityComponentPowerConnection", "PowerBase").to_f,
            power_draw: values.dig("Components", "EntityComponentPowerConnection", "PowerDraw").to_f,
            time_to_reach_draw_request: values.dig("Components", "EntityComponentPowerConnection", "TimeToReachDrawRequest").to_f,
            safeguard_priority: values.dig("Components", "EntityComponentPowerConnection", "SafeguardPriority").to_f,
            displayed_in_powered_item_list: values.dig("Components", "EntityComponentPowerConnection", "DisplayedInPoweredItemList").to_f,
            is_throttleable: values.dig("Components", "EntityComponentPowerConnection", "IsThrottleable").to_f,
            is_overclockable: values.dig("Components", "EntityComponentPowerConnection", "IsOverclockable").to_f,
            overclock_threshold_min: values.dig("Components", "EntityComponentPowerConnection", "OverclockThresholdMin").to_f,
            overclock_threshold_max: values.dig("Components", "EntityComponentPowerConnection", "OverclockThresholdMax").to_f,
            overpower_performance: values.dig("Components", "EntityComponentPowerConnection", "OverpowerPerformance").to_f,
            overclock_performance: values.dig("Components", "EntityComponentPowerConnection", "OverclockPerformance").to_f,
            power_to_em: values.dig("Components", "EntityComponentPowerConnection", "PowerToEM").to_f,
            decay_rate_of_em: values.dig("Components", "EntityComponentPowerConnection", "DecayRateOfEM").to_f
          }
        end

        if category == "cooler"
          cooling_rate = extract_resource_generation(values, "Coolant")
          if cooling_rate
            item[:type_data] = {cooling_rate: cooling_rate}
          end
        end

        if category == "relay"
          fuses = extract_relay_fuses(item)
          item[:type_data] = {fuses:} if fuses
        end

        if category == "powerplant"
          power_base = extract_resource_generation(values, "Power")
          if power_base
            item[:type_data] = {power_base: power_base}
          end
        end

        if type == "FuelTank" || type == "QuantumFuelTank"
          item[:type_data] = {
            capacity: values.dig("Components", "ResourceContainer", "capacity", "SStandardCargoUnit", "standardCargoUnits").to_f
          }
        end

        if values.dig("Components", "SCItemDockingTubeParams")
          refuel_data = {
            capture_radius: values.dig("Components", "SCItemDockingTubeParams", "CaptureRadius")&.to_f,
            fuel_flow_rate: extract_resource_consumption(values, "Fuel"),
            quantum_fuel_flow_rate: extract_resource_consumption(values, "QuantumFuel")
          }.compact

          item[:type_data] = (item[:type_data] || {}).merge(refuel_data) if refuel_data.present?
        end

        if values.dig("Components", "SCItemFuelIntakeParams")
          item[:type_data] = {
            fuel_push_rate: values.dig("Components", "SCItemFuelIntakeParams", "fuelPushRate").to_f,
            minimum_rate: values.dig("Components", "SCItemFuelIntakeParams", "minimumRate").to_f
          }
        end

        if values.dig("Components", "SCItemQuantumDriveParams")
          item[:type_data] = {
            quantum_fuel_requirement: values.dig("Components", "SCItemQuantumDriveParams", "quantumFuelRequirement").to_f,
            # Quantum-fuel consumption in milli-SCU per Gm of travel (from the
            # drive's "Travelling" resource state). Max jump range (Gm) =
            # quantum_fuel_tank_SCU * 1000 / quantum_fuel_consumption. Validated
            # exact vs erkul.games and spviewer.eu across S1-S4 drives.
            quantum_fuel_consumption: extract_resource_consumption(values, "QuantumFuel"),
            jump_range: values.dig("Components", "SCItemQuantumDriveParams", "jumpRange").to_f,
            disconnect_range: values.dig("Components", "SCItemQuantumDriveParams", "disconnectRange").to_f,
            drive_speed: values.dig("Components", "SCItemQuantumDriveParams", "params", "driveSpeed").to_f,
            cooldown_time: values.dig("Components", "SCItemQuantumDriveParams", "params", "cooldownTime").to_f,
            stage_one_accel_rate: values.dig("Components", "SCItemQuantumDriveParams", "params", "stageOneAccelRate").to_f,
            stage_two_accel_rate: values.dig("Components", "SCItemQuantumDriveParams", "params", "stageTwoAccelRate").to_f,
            engage_speed: values.dig("Components", "SCItemQuantumDriveParams", "params", "engageSpeed").to_f,
            calibration_rate: values.dig("Components", "SCItemQuantumDriveParams", "params", "calibrationRate").to_f,
            min_calibration_requirement: values.dig("Components", "SCItemQuantumDriveParams", "params", "minCalibrationRequirement").to_f,
            max_calibration_requirement: values.dig("Components", "SCItemQuantumDriveParams", "params", "maxCalibrationRequirement").to_f,
            calibration_process_angle_limit: values.dig("Components", "SCItemQuantumDriveParams", "params", "calibrationProcessAngleLimit").to_f,
            calibration_warning_angle_limit: values.dig("Components", "SCItemQuantumDriveParams", "params", "calibrationWarningAngleLimit").to_f,
            calibration_delay_in_seconds: values.dig("Components", "SCItemQuantumDriveParams", "params", "calibrationDelayInSeconds").to_f,
            spool_up_time: values.dig("Components", "SCItemQuantumDriveParams", "params", "spoolUpTime").to_f,
            interdiction_effect_time: values.dig("Components", "SCItemQuantumDriveParams", "params", "interdictionEffectTime")&.to_f,
            spline_jump_params: {
              drive_speed: values.dig("Components", "SCItemQuantumDriveParams", "splineJumpParams", "driveSpeed").to_f,
              cooldown_time: values.dig("Components", "SCItemQuantumDriveParams", "splineJumpParams", "cooldownTime").to_f,
              stage_one_accel_rate: values.dig("Components", "SCItemQuantumDriveParams", "splineJumpParams", "stageOneAccelRate").to_f,
              stage_two_accel_rate: values.dig("Components", "SCItemQuantumDriveParams", "splineJumpParams", "stageTwoAccelRate").to_f,
              engage_speed: values.dig("Components", "SCItemQuantumDriveParams", "splineJumpParams", "engageSpeed").to_f,
              calibration_rate: values.dig("Components", "SCItemQuantumDriveParams", "splineJumpParams", "calibrationRate").to_f,
              min_calibration_requirement: values.dig("Components", "SCItemQuantumDriveParams", "splineJumpParams", "minCalibrationRequirement").to_f,
              max_calibration_requirement: values.dig("Components", "SCItemQuantumDriveParams", "splineJumpParams", "maxCalibrationRequirement").to_f,
              calibration_process_angle_limit: values.dig("Components", "SCItemQuantumDriveParams", "splineJumpParams", "calibrationProcessAngleLimit").to_f,
              calibration_warning_angle_limit: values.dig("Components", "SCItemQuantumDriveParams", "splineJumpParams", "calibrationWarningAngleLimit").to_f,
              calibration_delay_in_seconds: values.dig("Components", "SCItemQuantumDriveParams", "splineJumpParams", "calibrationDelayInSeconds").to_f,
              spool_up_time: values.dig("Components", "SCItemQuantumDriveParams", "splineJumpParams", "spoolUpTime").to_f,
              interdiction_effect_time: values.dig("Components", "SCItemQuantumDriveParams", "splineJumpParams", "interdictionEffectTime")&.to_f
            }.compact,
            quantum_boost_params: {
              max_boost_speed: values.dig("Components", "SCItemQuantumDriveParams", "quantumBoostParams", "maxBoostSpeed").to_f,
              time_to_max_boost_speed: values.dig("Components", "SCItemQuantumDriveParams", "quantumBoostParams", "timeToMaxBoostSpeed").to_f,
              boost_use_time: values.dig("Components", "SCItemQuantumDriveParams", "quantumBoostParams", "boostUseTime").to_f,
              boost_recharge_time: values.dig("Components", "SCItemQuantumDriveParams", "quantumBoostParams", "boostRechargeTime").to_f,
              stop_time: values.dig("Components", "SCItemQuantumDriveParams", "quantumBoostParams", "stopTime").to_f,
              min_jump_distance: values.dig("Components", "SCItemQuantumDriveParams", "quantumBoostParams", "minJumpDistance").to_f,
              ifcs_handover_down_time: values.dig("Components", "SCItemQuantumDriveParams", "quantumBoostParams", "ifcsHandoverDownTime").to_f,
              ifcs_handover_respool_time: values.dig("Components", "SCItemQuantumDriveParams", "quantumBoostParams", "ifcsHandoverRespoolTime").to_f
            },
            jump_heat: extract_jump_heat(values.dig("Components", "SCItemQuantumDriveParams", "heatParams"))
          }.compact
        end

        if values.dig("Components", "SCItemJumpDriveParams")
          jump = values.dig("Components", "SCItemJumpDriveParams")
          item[:type_data] = {
            alignment_rate: jump["alignmentRate"]&.to_f,
            alignment_decay_rate: jump["alignmentDecayRate"]&.to_f,
            tuning_rate: jump["tuningRate"]&.to_f,
            tuning_decay_rate: jump["tuningDecayRate"]&.to_f,
            fuel_usage_efficiency_multiplier: jump["fuelUsageEfficiencyMultiplier"]&.to_f,
            **jump_drive_flight(jump["flightTuning"])
          }.compact
        end

        if values.dig("Components", "SCItemRadarComponentParams")
          radar = values.dig("Components", "SCItemRadarComponentParams")
          detections = radar.dig("signatureDetection", "SCItemRadarSignatureDetection")
          detections = [detections] if detections.is_a?(Hash)

          aim_assist = radar.dig("aimAssist")

          item[:type_data] = {
            signature_detection: extract_radar_signatures(detections),
            aim_assist_range: aim_assist&.dig("distanceMaxAssignment")&.to_f,
            aim_assist_min: aim_assist&.dig("distanceMinAssignment")&.to_f,
            aim_assist_buffer: aim_assist&.dig("outsideRangeBufferDistance")&.to_f,
            contact_sensitivity: extract_radar_contact_sensitivity(radar),
            ping_properties: {
              cooldown_time: radar.dig("pingProperties", "cooldownTime")&.to_f
            }
          }.compact
        end

        if values.dig("Components", "SSCItemSelfDestructComponentParams")
          item[:type_data] = {
            damage: values.dig("Components", "SSCItemSelfDestructComponentParams", "damage"),
            min_radius: values.dig("Components", "SSCItemSelfDestructComponentParams", "minRadius"),
            radius: values.dig("Components", "SSCItemSelfDestructComponentParams", "radius"),
            min_phys_radius: values.dig("Components", "SSCItemSelfDestructComponentParams", "minPhysRadius"),
            phys_radius: values.dig("Components", "SSCItemSelfDestructComponentParams", "physRadius"),
            time: values.dig("Components", "SSCItemSelfDestructComponentParams", "time")
          }
        end

        if values.dig("Components", "SCItemShieldGeneratorParams")
          item[:type_data] = {
            max_health: values.dig("Components", "SCItemShieldGeneratorParams", "MaxShieldHealth").to_f,
            max_regen: values.dig("Components", "SCItemShieldGeneratorParams", "MaxShieldRegen").to_f,
            decay_ratio: values.dig("Components", "SCItemShieldGeneratorParams", "DecayRatio").to_f,
            reserve_pool_initial_health_ratio: values.dig("Components", "SCItemShieldGeneratorParams", "ReservePoolInitialHealthRatio").to_f,
            reserve_pool_max_health_ratio: values.dig("Components", "SCItemShieldGeneratorParams", "ReservePoolMaxHealthRatio").to_f,
            reserve_pool_regen_rate_ratio: values.dig("Components", "SCItemShieldGeneratorParams", "ReservePoolRegenRateRatio").to_f,
            reserve_pool_drain_rate_ratio: values.dig("Components", "SCItemShieldGeneratorParams", "ReservePoolDrainRateRatio").to_f,
            downed_regen_delay: values.dig("Components", "SCItemShieldGeneratorParams", "DownedRegenDelay").to_f,
            damaged_regen_delay: values.dig("Components", "SCItemShieldGeneratorParams", "DamagedRegenDelay").to_f,
            electrical_charge_damage_resistance: values.dig("Components", "SCItemShieldGeneratorParams", "ElectricalChargeDamageResistance").to_f,
            stun_params: {
              min_alpha_damage_ratio: values.dig("Components", "SCItemShieldGeneratorParams", "stunParams", "minAlphaDamageRatio").to_f,
              max_alpha_damage_ratio: values.dig("Components", "SCItemShieldGeneratorParams", "stunParams", "maxAlphaDamageRatio").to_f,
              min_stun_time: values.dig("Components", "SCItemShieldGeneratorParams", "stunParams", "minStunTime").to_f,
              max_stun_time: values.dig("Components", "SCItemShieldGeneratorParams", "stunParams", "maxStunTime").to_f
            },
            resistance: extract_shield_damage_map(
              values.dig("Components", "SCItemShieldGeneratorParams", "ShieldResistance", "SShieldResistance")
            ),
            absorption: extract_shield_damage_map(
              values.dig("Components", "SCItemShieldGeneratorParams", "ShieldAbsorption", "SShieldAbsorption")
            ),
            power_ranges: extract_power_ranges(values)
          }

        end

        if values.dig("Components", "SCItemThrusterParams")
          thruster_class = if key.downcase.include?("vtol") || key.downcase.include?("turbine")
            :vtol
          elsif key.downcase.include?("retro")
            :retro
          elsif key.downcase.include?("mav")
            :mav
          elsif key.downcase.include?("aux")
            :aux
          elsif key.downcase.include?("main")
            :main
          end

          thruster = values.dig("Components", "SCItemThrusterParams")
          item[:type_data] = {
            thrust_capacity: thruster["thrustCapacity"].to_f,
            fuel_burn_rate_per10_k_newton: thruster["fuelBurnRatePer10KNewton"].to_f,
            # What the ship's fuel network draws: SCU per second for every 10 kN
            # of thrust. The attribute above predates the resource network and
            # takes a handful of placeholder values (a Scorpius's two retros
            # read 0.031 and 0.066 there and burn the same here).
            fuel_burn_scu_per10_k_newton: thruster.dig(
              "fuelBurnRatePer10KNewtonRN", "SStandardResourceUnit", "standardResourceUnits"
            )&.to_f,
            thruster_type: thruster["thrusterType"],
            thruster_class:,
            vtol_only: (thruster["onlyActiveInVTOL"] == "1") || nil,
            gimbal: extract_thruster_gimbal(thruster["gimbal"])
          }.compact
        end

        if values.dig("Components", "SCItemEMPParams")
          item[:type_data] = {
            charge_time: values.dig("Components", "SCItemEMPParams", "chargeTime").to_f,
            distortion_damage: values.dig("Components", "SCItemEMPParams", "distortionDamage").to_f,
            emp_radius: values.dig("Components", "SCItemEMPParams", "empRadius").to_f,
            min_emp_radius: values.dig("Components", "SCItemEMPParams", "minEmpRadius").to_f,
            phys_radius: values.dig("Components", "SCItemEMPParams", "physRadius").to_f,
            min_phys_radius: values.dig("Components", "SCItemEMPParams", "minPhysRadius").to_f,
            pressure: values.dig("Components", "SCItemEMPParams", "pressure").to_f,
            unleash_time: values.dig("Components", "SCItemEMPParams", "unleashTime").to_f,
            cooldown_time: values.dig("Components", "SCItemEMPParams", "cooldownTime").to_f
          }
        end

        if (ifcs = values.dig("Components", "IFCSParams"))
          item[:type_data] = extract_flight_controller(ifcs)
        end

        if values.dig("Components", "SCItemQuantumInterdictionGeneratorParams")
          item[:type_data] = {
            base_power_draw_fraction: values.dig("Components", "SCItemQuantumInterdictionGeneratorParams", "basePowerDrawFraction").to_f,
            pulse_power_fraction: values.dig("Components", "SCItemQuantumInterdictionGeneratorParams", "pulsePowerFraction").to_f,
            jammer_power_fraction: values.dig("Components", "SCItemQuantumInterdictionGeneratorParams", "jammerPowerFraction").to_f,
            jammer_settings: {
              jammer_range: values.dig("Components", "SCItemQuantumInterdictionGeneratorParams", "jammerSettings", "SCItemQuantumJammerParams", "jammerRange").to_f,
              max_power_draw: values.dig("Components", "SCItemQuantumInterdictionGeneratorParams", "jammerSettings", "SCItemQuantumJammerParams", "maxPowerDraw").to_f,
              green_zone_check_range: values.dig("Components", "SCItemQuantumInterdictionGeneratorParams", "jammerSettings", "SCItemQuantumJammerParams", "greenZoneCheckRange").to_f
            },
            quantum_interdiction_pulse_settings: {
              charge_time_secs: values.dig("Components", "SCItemQuantumInterdictionGeneratorParams", "quantumInterdictionPulseSettings", "SCItemQuantumInterdictionPulseParams", "chargeTimeSecs").to_f,
              discharge_time_secs: values.dig("Components", "SCItemQuantumInterdictionGeneratorParams", "quantumInterdictionPulseSettings", "SCItemQuantumInterdictionPulseParams", "dischargeTimeSecs").to_f,
              cooldown_time_secs: values.dig("Components", "SCItemQuantumInterdictionGeneratorParams", "quantumInterdictionPulseSettings", "SCItemQuantumInterdictionPulseParams", "cooldownTimeSecs").to_f,
              radius_meters: values.dig("Components", "SCItemQuantumInterdictionGeneratorParams", "quantumInterdictionPulseSettings", "SCItemQuantumInterdictionPulseParams", "radiusMeters").to_f,
              decrease_charge_rate_time_seconds: values.dig("Components", "SCItemQuantumInterdictionGeneratorParams", "quantumInterdictionPulseSettings", "SCItemQuantumInterdictionPulseParams", "decreaseChargeRateTimeSeconds").to_f,
              increase_charge_rate_time_seconds: values.dig("Components", "SCItemQuantumInterdictionGeneratorParams", "quantumInterdictionPulseSettings", "SCItemQuantumInterdictionPulseParams", "increaseChargeRateTimeSeconds").to_f,
              activation_phase_duration_seconds: values.dig("Components", "SCItemQuantumInterdictionGeneratorParams", "quantumInterdictionPulseSettings", "SCItemQuantumInterdictionPulseParams", "activationPhaseDuration_seconds").to_f,
              disperse_charge_time_seconds: values.dig("Components", "SCItemQuantumInterdictionGeneratorParams", "quantumInterdictionPulseSettings", "SCItemQuantumInterdictionPulseParams", "disperseChargeTimeSeconds").to_f,
              max_power_draw: values.dig("Components", "SCItemQuantumInterdictionGeneratorParams", "quantumInterdictionPulseSettings", "SCItemQuantumInterdictionPulseParams", "maxPowerDraw").to_f,
              stop_charging_power_draw_fraction: values.dig("Components", "SCItemQuantumInterdictionGeneratorParams", "quantumInterdictionPulseSettings", "SCItemQuantumInterdictionPulseParams", "stopChargingPowerDrawFraction").to_f,
              max_charge_rate_power_draw_fraction: values.dig("Components", "SCItemQuantumInterdictionGeneratorParams", "quantumInterdictionPulseSettings", "SCItemQuantumInterdictionPulseParams", "maxChargeRatePowerDrawFraction").to_f,
              active_power_draw_fraction: values.dig("Components", "SCItemQuantumInterdictionGeneratorParams", "quantumInterdictionPulseSettings", "SCItemQuantumInterdictionPulseParams", "activePowerDrawFraction").to_f,
              tethering_power_draw_fraction: values.dig("Components", "SCItemQuantumInterdictionGeneratorParams", "quantumInterdictionPulseSettings", "SCItemQuantumInterdictionPulseParams", "tetheringPowerDrawFraction").to_f,
              green_zone_check_range: values.dig("Components", "SCItemQuantumInterdictionGeneratorParams", "quantumInterdictionPulseSettings", "SCItemQuantumInterdictionPulseParams", "greenZoneCheckRange").to_f
            }
          }
        end

        if values.dig("Components", "ResourceContainer")
          item[:type_data] = {
            capacity: values.dig("Components", "ResourceContainer", "capacity", "SStandardCargoUnit", "standardCargoUnits")&.to_f
          }
        end

        if values.dig("Components", "SCItemWeaponComponentParams")
          weapon_data = values.dig("Components", "SCItemWeaponComponentParams")
          fire_actions = extract_fire_actions(weapon_data)
          fire_actions = fire_actions.is_a?(Array) ? fire_actions.first : fire_actions

          ammo_ref = values.dig("Components", "SAmmoContainerComponentParams", "ammoParamsRecord")
          ammo = ammo_params[ammo_ref] if ammo_ref.present?

          beam = weapon_data.dig("fireActions", "SWeaponActionFireBeamParams")
          beam = beam.is_a?(Array) ? beam.first : beam

          tractor = weapon_data.dig("fireActions", "SWeaponActionFireTractorBeamParams")
          tractor = tractor.is_a?(Array) ? tractor.first : tractor

          if tractor.present?
            item[:type_data] = extract_tractor_beam_data(tractor)
          elsif beam.present?
            item[:type_data] = extract_beam_weapon_data(beam).merge({heat: extract_weapon_heat(weapon_data)}.compact)

            mining = extract_mining_laser_data(values, weapon_data)
            item[:type_data][:mining] = mining if mining.present?
          else
            charged = weapon_data.dig("fireActions", "SWeaponActionFireChargedParams")
            charged = charged.is_a?(Array) ? charged.first : charged

            projectile_speed = ammo&.dig("speed")&.to_f
            projectile_lifetime = ammo&.dig("lifetime")&.to_f

            max_ammo = values.dig("Components", "SAmmoContainerComponentParams", "maxAmmoCount")&.to_i

            type_data = {
              fire_rate: fire_actions&.dig("fireRate")&.to_f,
              heat_per_shot: fire_actions&.dig("heatPerShot")&.to_f,
              damage_per_shot: extract_ammo_damage(ammo),
              penetration: extract_ammo_penetration(ammo),
              pellets_per_shot: fire_actions&.dig("launchParams", "SProjectileLauncher", "pelletCount")&.to_i,
              speed: projectile_speed,
              range: (projectile_speed && projectile_lifetime) ? (projectile_speed * projectile_lifetime).round(1) : nil,
              ammo_cost: fire_actions&.dig("launchParams", "SProjectileLauncher", "ammoCost")&.to_i,
              max_ammo: max_ammo,
              spread: extract_weapon_spread(fire_actions),
              countermeasure: extract_countermeasure(ammo)
            }

            if charged.present?
              type_data[:charge_time] = charged["chargeTime"]&.to_f
              type_data[:overcharge_time] = charged["overchargeTime"]&.to_f
            end

            regen = weapon_data.dig("weaponRegenConsumerParams", "SWeaponRegenConsumerParams")
            if regen.present?
              type_data[:regen] = {
                max_ammo_load: regen["maxAmmoLoad"]&.to_f,
                max_regen_per_second: regen["maxRegenPerSec"]&.to_f,
                cost_per_bullet: regen["regenerationCostPerBullet"]&.to_f,
                regeneration_cooldown: regen["regenerationCooldown"]&.to_f,
                requested_regen_per_second: regen["requestedRegenPerSec"]&.to_f,
                requested_ammo_load: regen["requestedAmmoLoad"]&.to_f
              }.compact
            end

            type_data[:heat] = extract_weapon_heat(weapon_data)

            # Steady-state Power draw (resource units/s), used to size the ship's
            # shared weapon-power pool for sustained-DPS throttling.
            power_consumption = extract_resource_consumption(values, "Power")
            type_data[:power_consumption] = power_consumption if power_consumption.present?

            item[:type_data] = type_data.compact
          end
        end

        if values.dig("Components", "SCItemMissileParams")
          missile_data = values.dig("Components", "SCItemMissileParams")
          explosion = missile_data.dig("explosionParams") if missile_data.dig("explosionParams").is_a?(Hash)
          targeting = missile_data.dig("targetingParams") if missile_data.dig("targetingParams").is_a?(Hash)
          gcs = missile_data.dig("GCSParams") if missile_data.dig("GCSParams").is_a?(Hash)

          damage_per_shot = ordnance_damage(explosion)

          missile_speed = gcs&.dig("linearSpeed")&.to_f
          max_lifetime = missile_data["maxLifetime"]&.to_f

          item[:type_data] = {
            damage_per_shot:,
            lock_time: targeting&.dig("lockTime")&.to_f,
            lock_range_min: targeting&.dig("lockRangeMin")&.to_f,
            lock_range_max: targeting&.dig("lockRangeMax")&.to_f,
            lock_angle: targeting&.dig("lockingAngle")&.to_f,
            tracking_signal: targeting&.dig("trackingSignalType"),
            tracking_signal_min: targeting&.dig("trackingSignalMin")&.to_f,
            signal_resilience_min: targeting&.dig("signalResilienceMin")&.to_f,
            signal_resilience_max: targeting&.dig("signalResilienceMax")&.to_f,
            dumbfire: flag_or_nil(targeting&.dig("allowDumbFiring")),
            speed: missile_speed,
            range: (missile_speed && max_lifetime) ? (missile_speed * max_lifetime).round(1) : nil,
            max_lifetime:,
            boost_phase_duration: gcs&.dig("boostPhaseDuration")&.to_f,
            terminal_phase_time: gcs&.dig("terminalPhaseEngagementTime")&.to_f,
            terminal_phase_angle: gcs&.dig("terminalPhaseEngagementAngle")&.to_f,
            fuel_tank_size: gcs&.dig("fuelTankSize")&.to_f,
            **ordnance_fuse(missile_data, explosion)
          }.compact
        end

        # A bomb is a missile with no seeker: it falls rather than flies, so it
        # carries a drop-angle limit where a missile carries its lock.
        if values.dig("Components", "SCItemBombParams")
          bomb_data = values.dig("Components", "SCItemBombParams")
          explosion = bomb_data["explosionParams"] if bomb_data["explosionParams"].is_a?(Hash)

          item[:type_data] = {
            damage_per_shot: ordnance_damage(explosion),
            max_lifetime: bomb_data["maxLifetime"]&.to_f,
            max_drop_angle: bomb_data["maximumDropAngleFromFlatFlight"]&.to_f,
            **ordnance_fuse(bomb_data, explosion)
          }.compact
        end

        if values.dig("Components", "SCItemMissileRackParams")
          rack_data = values.dig("Components", "SCItemMissileRackParams")

          item[:type_data] = {
            launch_delay: rack_data["launchDelay"]&.to_f,
            ignite_on_pylon: flag_or_nil(rack_data["igniteOnPylon"])
          }.compact
        end

        if values.dig("Components", "SCItemVehicleArmorParams")
          armor_data = values.dig("Components", "SCItemVehicleArmorParams")
          damage_info = armor_data.dig("damageMultiplier", "DamageInfo") if armor_data.dig("damageMultiplier").is_a?(Hash)
          deflection = armor_data.dig("armorDeflection", "deflectionValue")
          resistances = values.dig("Components", "SHealthComponentParams", "DamageResistances", "DamageResistance")
          item[:type_data] = {
            health: values.dig("Components", "SHealthComponentParams", "Health")&.to_f,
            self_resistance_physical: resistances&.dig("PhysicalResistance", "Multiplier")&.to_f,
            self_resistance_energy: resistances&.dig("EnergyResistance", "Multiplier")&.to_f,
            self_resistance_distortion: resistances&.dig("DistortionResistance", "Multiplier")&.to_f,
            self_resistance_thermal: resistances&.dig("ThermalResistance", "Multiplier")&.to_f,
            damage_physical: damage_info&.dig("DamagePhysical")&.to_f,
            damage_energy: damage_info&.dig("DamageEnergy")&.to_f,
            damage_distortion: damage_info&.dig("DamageDistortion")&.to_f,
            damage_thermal: damage_info&.dig("DamageThermal")&.to_f,
            damage_biochemical: damage_info&.dig("DamageBiochemical")&.to_f,
            damage_stun: damage_info&.dig("DamageStun")&.to_f,
            deflection_physical: deflection&.dig("DamagePhysical")&.to_f,
            deflection_energy: deflection&.dig("DamageEnergy")&.to_f,
            deflection_distortion: deflection&.dig("DamageDistortion")&.to_f,
            deflection_thermal: deflection&.dig("DamageThermal")&.to_f,
            signal_infrared: armor_data["signalInfrared"]&.to_f,
            signal_electromagnetic: armor_data["signalElectromagnetic"]&.to_f,
            signal_cross_section: armor_data["signalCrossSection"]&.to_f
          }.compact
        end

        if item[:type_data].present? && type == "WeaponGun"
          item[:type_data][:weapon_class] = extract_item_class(tags)
          item[:type_data][:mountable] = tags.include?("weaponMountUsable")
          item[:type_data][:gimbal_mode] = extract_gimbal_mode(values.dig("Components", "SCItemWeaponComponentParams"))
          item[:type_data][:aim_assist] = extract_aim_assist(values.dig("Components", "SCItemWeaponComponentParams"))
          item[:type_data].compact!
        end

        if type == "MiningModifier"
          mining_module = extract_mining_module_data(values)
          item[:type_data] = mining_module if mining_module.present?
        end

        if type == "SalvageModifier"
          salvage_modifier = extract_salvage_modifier_data(values)
          item[:type_data] = salvage_modifier if salvage_modifier.present?
        end

        # A shield controller decides whether the ship's shield is one bubble or
        # four faces a pilot can shift strength between.
        if (emitter = values.dig("Components", "SCItemShieldEmitterParams"))
          item[:type_data] = {
            face_type: emitter["FaceType"]&.downcase,
            max_reallocation: emitter["MaxReallocation"]&.to_f,
            reconfiguration_cooldown: emitter["ReconfigurationCooldown"]&.to_f
          }.compact
        end

        # How many missiles the ship can hold locked and armed at once, and how
        # soon it may fire the next.
        if (missile_controller = values.dig("Components", "SCItemMissileControllerParams"))
          item[:type_data] = {
            max_armed_missiles: missile_controller["maxArmedMissiles"]&.to_i,
            launch_cooldown: missile_controller["launchCooldownTime"]&.to_f,
            lock_angle: missile_controller["lockAngleAtMax"]&.to_f
          }.compact
        end

        # How a ship salvages a hull whole -- fracturing it and grinding it
        # down -- and the crates its filler stations pack, all of which the game
        # keeps on the salvage controller rather than on the arm or the intake.
        if (salvage_controller = values.dig("Components", "SCItemSalvageControllerParams"))
          salvage = extract_salvage_controller_data(salvage_controller)
          item[:type_data] = salvage if salvage.present?
        end

        if values.dig("Components", "SCItemTurretParams")
          turret_data = values.dig("Components", "SCItemTurretParams")
          item[:type_data] = {
            yaw_speed: extract_turret_axis_speed(turret_data, "yawAxis"),
            pitch_speed: extract_turret_axis_speed(turret_data, "pitchAxis"),
            **turret_limits(turret_data),
            control: extract_turret_control(values, turret_data, item[:sub_type], tags)
          }.compact
        end

        # Power draw + its power-range modifier for power-drawing components —
        # inputs for the ship-wide power-allocation sim. Any component that draws Power gets this, even ones
        # without their own type_data block (e.g. life support), so the sim sees
        # every power consumer.
        life_support = extract_resource_generation(values, "LifeSupport")
        if life_support.present?
          item[:type_data] = {} unless item[:type_data].is_a?(Hash)
          item[:type_data][:life_support_generation] = life_support
        end

        power_draw = extract_resource_consumption(values, "Power")
        if power_draw.present?
          item[:type_data] = {} unless item[:type_data].is_a?(Hash)
          item[:type_data][:power_consumption] ||= power_draw
          minimum_fraction = extract_power_minimum_fraction(values)
          item[:type_data][:power_minimum_fraction] ||= minimum_fraction if minimum_fraction.present?
        end

        # Signature emission (EM/IR) + its power-range modifier — captured for
        # every resource-network component, including power plants (which
        # produce, not consume, power but are the ship's biggest EM source).
        signature = extract_signature(values)
        power_ranges = extract_power_ranges(values)
        if signature.present? || power_ranges.present?
          item[:type_data] = {} unless item[:type_data].is_a?(Hash)
          item[:type_data][:power_ranges] ||= power_ranges if power_ranges.present?
          if signature.present?
            item[:type_data][:signature_em] ||= signature[:em] unless signature[:em].nil?
            item[:type_data][:signature_ir] ||= signature[:ir] unless signature[:ir].nil?
          end
        end

        item
      end

      # The AttachDef `Tags` attribute mixes manufacturer codes, engine flags and
      # a weapon's class ("BallisticGatling", "LaserRepeater"). Only the class is
      # useful, and it is the only classification the game files give us — Type
      # and SubType are the far coarser "WeaponGun" / "Gun".
      ITEM_CLASS_TAGS = %w[
        BallisticGatling BallisticCannon BallisticRepeater
        LaserCannon LaserRepeater LaserGatling
        DistortionCannon DistortionRepeater DistortionScatterGun
        PlasmaCannon NeutronCannon TachyonCannon
        ScatterGun MassDriver
      ].freeze

      # The afterburner block the flight numbers are read from. Controllers
      # carry a second one, `afterburnerNew`, but it holds the same values on
      # every controller -- a default, not a ship's tuning -- while this one
      # differs ship by ship.
      FLIGHT_AFTERBURNER_BLOCK = "afterburner"

      private def extract_flight_controller(ifcs)
        rotation = ifcs["maxAngularVelocity"] || {}
        afterburner = ifcs[FLIGHT_AFTERBURNER_BLOCK] || {}
        multiplier = afterburner["afterburnAngVelocityMultiplier"] || {}

        {
          scm_speed: ifcs["scmSpeed"].to_f,
          scm_speed_boosted: ifcs["boostSpeedForward"].to_f,
          reverse_speed_boosted: ifcs["boostSpeedBackward"].to_f,
          max_speed: ifcs["maxSpeed"].to_f,
          angular_velocity: {
            pitch: rotation["x"].to_f,
            yaw: rotation["z"].to_f,
            roll: rotation["y"].to_f
          },
          boosted_angular_velocity: {
            pitch: rotation["x"].to_f * multiplier["x"].to_f,
            yaw: rotation["z"].to_f * multiplier["z"].to_f,
            roll: rotation["y"].to_f * multiplier["y"].to_f
          },
          boost_capacitor: extract_boost_capacitor(afterburner)
        }.compact
      end

      # The boost pool: what it holds, what boosting spends from it per second
      # while idle, thrusting and turning, and how it refills. The ramps are how
      # long boost takes to reach full effect and to let go of it.
      private def extract_boost_capacitor(afterburner)
        figures = {
          capacity: afterburner["capacitorMax"],
          regen_per_second: afterburner["capacitorRegenPerSec"],
          regen_delay: afterburner["capacitorRegenDelayAfterUse"],
          idle_cost: afterburner["capacitorAfterburnerIdleCost"],
          linear_cost: afterburner["capacitorAfterburnerLinearCost"],
          angular_cost: afterburner["capacitorAfterburnerAngularCost"],
          threshold_ratio: afterburner["afterburnerCapacitorThresholdRatio"],
          pre_delay: afterburner["afterburnerPreDelayTime"],
          ramp_up_time: afterburner["afterburnerRampUpTime"],
          ramp_down_time: afterburner["afterburnerRampDownTime"]
        }.compact.transform_values(&:to_f)

        figures.presence
      end

      # A mount turns on one joint per axis, each with its own top speed in
      # degrees per second.
      private def extract_turret_axis_speed(turret_data, axis)
        speeds = turret_axis_params(turret_data, axis).filter_map { |params| params["speed"]&.to_f }

        speeds.max
      end

      private def turret_limits(turret_data)
        yaw = extract_turret_axis_limits(turret_data, "yawAxis")
        pitch = extract_turret_axis_limits(turret_data, "pitchAxis")

        {
          min_yaw: yaw[:min],
          max_yaw: yaw[:max],
          yaw_limits_vary: yaw[:vary],
          min_pitch: pitch[:min],
          max_pitch: pitch[:max],
          pitch_limits_vary: pitch[:vary]
        }
      end

      # How far a mount turns on one axis, in degrees from centre, as one
      # interval the mount can actually sweep. A fixed limit is one interval; a
      # limit tied to another joint's rotation -- a turret that cannot pitch
      # down into its own hull when facing aft -- is one per rotation, and the
      # widest of them is kept, with `vary` saying the others are narrower.
      # Ends are never mixed across rotations or joints: two half turns are
      # not a full one. Where two joints share an axis, a base and the gun
      # cradle on it, the wider joint describes the mount.
      #
      # Limits a ship overrides through a tag on its port are left out: they
      # describe that one installation, not the mount.
      private def extract_turret_axis_limits(turret_data, axis)
        joints = turret_axis_params(turret_data, axis).filter_map do |params|
          intervals = turret_angle_intervals(params["angleLimits"] || {})
          next if intervals.empty?

          {interval: intervals.max_by { |low, high| high - low }, vary: intervals.uniq.size > 1}
        end

        widest = joints.max_by { |joint| joint[:interval].last - joint[:interval].first }
        return {} unless widest

        {min: widest[:interval].first, max: widest[:interval].last, vary: widest[:vary] || nil}.compact
      end

      private def turret_angle_intervals(limits)
        pairs = if (standard = limits["SCItemTurretStandardAngleLimitParams"])
          [[standard["LowestAngle"], standard["HighestAngle"]]]
        else
          Array.wrap(limits.dig("SCItemTurretCustomAngleLimitParams", "AngleLimits", "SCItemTurretCustomAngleLimit"))
            .map { |limit| [limit["LowestAngle"], limit["HighestAngle"]] }
        end

        pairs.select { |low, high| low.present? && high.present? }.map { |low, high| [low.to_f, high.to_f] }
      end

      # A slaved joint only follows another one, so it says nothing about how
      # the operator can aim.
      private def turret_axis_params(turret_data, axis)
        joints = Array.wrap(turret_data.dig("movementList", "SCItemTurretJointMovementParams"))

        joints.reject { |joint| joint["slavedOnly"] == "1" }.filter_map do |joint|
          Array.wrap(joint[axis]).first&.dig("SCItemTurretJointMovementAxisParams")
        end
      end

      # Who aims the mount. Nothing marks a pilot's gimbal as such: it is the
      # mount with none of these, and a gimbal inside a manned or remote turret
      # is aimed by that turret's operator instead.
      private def extract_turret_control(values, turret_data, sub_type, tags)
        if sub_type == "PDCTurret" || tags.map { |tag| tag.delete_prefix("$") }.include?("PDC")
          "pds"
        elsif turret_data.dig("remoteTurret", "SCItemTurretRemoteParams").present?
          "remote"
        elsif sub_type == "MannedTurret" || values.dig("Components", "SCItemSeatParams").present?
          "manned"
        end
      end

      # The heat a quantum drive puts out in each phase of a jump. Every drive
      # in the current build gives all five the same figure, but they are five
      # values in the files and are kept as such.
      private def extract_jump_heat(heat)
        return if heat.blank?

        {
          pre_ramp_up: heat["preRampUpThermalEnergyDraw"]&.to_f,
          ramp_up: heat["rampUpThermalEnergyDraw"]&.to_f,
          in_flight: heat["inFlightThermalEnergyDraw"]&.to_f,
          ramp_down: heat["rampDownThermalEnergyDraw"]&.to_f,
          post_ramp_down: heat["postRampDownThermalEnergyDraw"]&.to_f
        }.compact.presence
      end

      # The levels at which a component starts to misfire, one per stat, as
      # fractions: heat, distortion, damage and wear (`degradation`, the stat
      # the item's wear accumulators build up). The files name them trigger
      # conditions but not what each fraction is measured against. The window
      # is the block's own min/max length in seconds -- not how long a single
      # misfire lasts, which each misfire event states separately.
      #
      # Only the stat condition is read. A block without one -- relays and
      # batteries carry just the window, or a functionality condition -- has
      # no trigger levels to show.
      private def extract_misfire(values)
        params = values.dig("Components", "EntityComponentMisfireParams")
        return if params.blank?

        condition = Array.wrap(params.dig("triggerConditions", "SMisfireStatCondition")).first
        return if condition.blank?

        {
          heat: condition["heat"]&.to_f,
          distortion: condition["distortion"]&.to_f,
          damage: condition["damage"]&.to_f,
          wear: condition["degradation"]&.to_f,
          min_window: params["minWindowLength"]&.to_f,
          max_window: params["maxWindowLength"]&.to_f
        }.compact
      end

      # The temperature model an item runs on, in kelvin. It lives on the
      # item's physics controller, and most items carry the block switched
      # off -- guns and coolers among them -- which leaves them without one.
      #
      # The overheat thresholds and the misfire range only mean something on
      # an item that can overheat; IR from temperature only on one whose
      # signature is driven by it.
      private def extract_temperature(values)
        temperature = values.dig("Components", "SEntityPhysicsControllerParams", "PhysType")
          &.values&.find { |physics| physics.is_a?(Hash) && physics["temperature"] }
          &.dig("temperature")

        return if temperature.blank? || temperature["enable"] != "1"

        resource = temperature["itemResourceParams"] || {}
        signature = temperature["signatureParams"] || {}
        misfire = temperature["misfireTemperatureRange"] || {}

        result = {min_cooling_temperature: resource["minCoolingTemperature"]&.to_f}

        if resource["enableOverheat"] == "1"
          result.merge!(
            overheat_temperature: resource["overheatTemperature"]&.to_f,
            overheat_warning_temperature: resource["overheatWarningTemperature"]&.to_f,
            overheat_recovery_temperature: resource["overheatRecoveryTemperature"]&.to_f,
            misfire_min_temperature: misfire["minimum"]&.to_f,
            misfire_max_temperature: misfire["maximum"]&.to_f
          )
        end

        if signature["enable"] == "1"
          result[:ir_start_temperature] = signature["minimumTemperatureForIR"]&.to_f
          result[:ir_per_kelvin] = signature["temperatureToIR"]&.to_f
        end

        result.compact
      end

      private def extract_item_class(tags)
        # Longest match first so "DistortionScatterGun" is not read as
        # "ScatterGun", and tolerate the vendor-prefixed forms the files use
        # (e.g. "BANU_TachyonCannon").
        ITEM_CLASS_TAGS
          .sort_by { |candidate| -candidate.length }
          .find { |candidate| tags.any? { |tag| tag.end_with?(candidate) } }
      end

      DAMAGE_RESISTANCES = {
        physical: "PhysicalResistance",
        energy: "EnergyResistance",
        distortion: "DistortionResistance",
        thermal: "ThermalResistance",
        biochemical: "BiochemicalResistance",
        stun: "StunResistance"
      }.freeze

      # What it takes to break a component and bring it back, read the same way
      # for every item: health and the damage multipliers it takes, its mass,
      # the one-off repair it runs on its own, and how much distortion it soaks
      # up before it shuts down. An item missing a block has none of it -- one
      # with no distortion block cannot be distorted at all.
      private def extract_durability(components)
        health = components["SHealthComponentParams"]
        resistances = health&.dig("DamageResistances", "DamageResistance")
        repair = components.dig("ItemResourceComponentParams", "selfRepair")
        distortion = components["SDistortionParams"]

        {
          health: health&.dig("Health")&.to_f,
          mass: extract_mass(components),
          # Always written beside health, at the game's default of 1 -- the full
          # hit -- for a type the item does not name. Every health block in the
          # files carries these; that they always come together is also what
          # tells a build this parser wrote from one written before it read them.
          resistances: health && DAMAGE_RESISTANCES.to_h { |key, name|
            [key, resistances&.dig(name, "Multiplier")&.to_f || 1.0]
          },
          self_repair: repair && {
            time: repair["timeToRepair"]&.to_f,
            health_ratio: repair["healthRatio"]&.to_f,
            max_repairs: repair["maxRepairCount"]&.to_i
          }.compact.presence,
          distortion: distortion && {
            maximum: distortion["Maximum"]&.to_f,
            warning_ratio: distortion["WarningRatio"]&.to_f,
            recovery_ratio: distortion["RecoveryRatio"]&.to_f,
            decay_rate: distortion["DecayRate"]&.to_f,
            decay_delay: distortion["DecayDelay"]&.to_f
          }.compact.presence
        }.compact
      end

      # Rigid for nearly every item, static for a handful of fixtures; either
      # names its mass the same way.
      private def extract_mass(components)
        physics = components.dig("SEntityPhysicsControllerParams", "PhysType")
        return unless physics.is_a?(Hash)

        physics.values.filter_map { |params| params["Mass"] if params.is_a?(Hash) }.first&.to_f
      end

      private def extract_item_loadout(values)
        loadout = values.dig("Components", "SItemPortContainerComponentParams", "Ports", "SItemPortDef") || []
        unless loadout.is_a?(Array)
          loadout = [loadout]
        end

        return if loadout.blank?

        loadout.filter_map do |item|
          name = item.dig("Name")

          next if blacklisted_item_key?(name)

          types = item.dig("Types", "SItemPortDefTypes")
          if types.present? && !types.is_a?(Array)
            types = [types]
          elsif types.blank?
            types = []
          end

          {
            name:,
            min_size: item.dig("MinSize"),
            max_size: item.dig("MaxSize"),
            port_tags: normalize_tags(item.dig("PortTags")),
            required_tags: normalize_tags(item.dig("RequiredPortTags")),
            flags: normalize_tags(item.dig("Flags")),
            types: types.map do |type|
              type.dig("Type")
            end,
            sub_types: port_def_sub_types(types)
          }
        end
      end

      private def extract_item_default_loadout(default_loadout_params)
        loadout = (default_loadout_params.dig("loadout").is_a?(String) ? {} : default_loadout_params.dig("loadout")) || {}
        loadout_params = loadout.dig("SItemPortLoadoutManualParams", "entries", "SItemPortLoadoutEntryParams")
        loadout_params = loadout_from_xml(loadout) if loadout_params.blank?
        loadout_params = [] if loadout_params.blank?
        loadout_params = [loadout_params] unless loadout_params.is_a?(Array)

        loadout_params.filter_map do |entry|
          name = value_or_nil(entry.dig("itemPortName"))

          next if blacklisted_item_key?(name)

          {
            name:,
            key: value_or_nil(entry["entityClassName"]),
            ref: value_or_nil(entry["entityClassReference"]),
            default_loadout: extract_item_default_loadout(entry)
          }
        end
      end

      private def loadout_from_xml(loadout)
        xml_params = loadout.dig("SItemPortLoadoutXMLParams")

        return if xml_params.blank?

        loadout_path = xml_params.dig("loadoutPath")

        return if loadout_path.blank?

        xml_loadout = load_scripts_data(loadout_path)

        return if xml_loadout.blank? || xml_loadout[:values].blank?

        items = xml_loadout[:values].dig("Items", "Item")
        if items.is_a?(Hash)
          items = [items]
        end
        items = [] if items.blank?
        items.map do |item|
          {
            "itemPortName" => item.dig("portName"),
            "entityClassName" => item.dig("itemName")
          }
        end
      end

      # Guns name two shared records by reference: what changes while the gun
      # runs in gimbal mode, and how far the game nudges its shots onto a
      # target.
      private def load_weapon_records
        @weapon_records = {}
        Dir.glob("#{base_path}/#{FOUNDRY_PATH}/entities/scitem/ships/weapons/{weapongimbalmodemodifiers,weaponaimableangles}/*.xml").each do |file|
          values = Hash.from_xml(File.read(file)).values.first
          ref = values&.dig("__ref")
          @weapon_records[ref] = values if ref.present?
        end
      end

      # A gimbal-mode record holds one modifier set per entry and nothing on the
      # gun says which entry applies to it, so a multiplier is only carried when
      # every entry agrees on it. The fire-rate penalty does, on every record in
      # use; the spread change differs between entries of the default record.
      #
      # A reference that resolves to no record carries nothing: an unknown
      # penalty is not the same as none.
      private def extract_gimbal_mode(weapon_data)
        record = @weapon_records[weapon_data&.dig("gimbalModeModifierRecord")]
        return if record.blank?

        entries = Array.wrap(record.dig("weaponGimbalModeModifiers", "SWeaponModifierParams")).filter_map { |entry| entry["weaponStats"] }
        return if entries.empty?

        agreed = ->(values) { values.uniq.one? ? values.first&.to_f : nil }

        {
          fire_rate_multiplier: agreed.call(entries.map { |stats| stats["fireRateMultiplier"] }),
          spread_min_multiplier: agreed.call(entries.map { |stats| stats.dig("spreadModifier", "minMultiplier") }),
          spread_max_multiplier: agreed.call(entries.map { |stats| stats.dig("spreadModifier", "maxMultiplier") })
        }.compact.presence
      end

      # Degrees the game bends a shot towards the target: `nudge` at any range,
      # and a wider cone between the two close-range distances. The null record
      # is all zeros, which is a gun with no assist rather than one with a
      # zero-degree cone.
      private def extract_aim_assist(weapon_data)
        record = @weapon_records[weapon_data&.dig("aimableAnglesRecord")]
        return if record.blank?

        assist = {
          nudge_angle: record["maxNudgeAngle"]&.to_f,
          inner_angle: record["innerThresholdAngle"]&.to_f,
          outer_angle: record["outerThresholdAngle"]&.to_f,
          close_range_min: record["closeDistanceMinRange"]&.to_f,
          close_range_max: record["closeDistanceMaxRange"]&.to_f,
          close_inner_angle: record["closeDistanceInnerAngle"]&.to_f,
          close_outer_angle: record["closeDistanceOuterAngle"]&.to_f
        }.compact

        assist.values.all?(&:zero?) ? nil : assist.presence
      end

      # What a launched decoy or noise cloud presents to a seeker, from launch
      # to burn-out, and how long it lasts: a flare for its projectile's
      # lifetime, a noise cloud for its own volume lifetime once it spawns.
      private def extract_countermeasure(ammo)
        params = ammo&.dig("projectileParams", "CounterMeasureProjectileParams", "typeParams")
        return if params.blank?

        flare = params["CounterMeasureFlareParams"]
        chaff = params["CounterMeasureChaffParams"]
        signature = flare || chaff
        return if signature.blank?

        range = ->(name) {
          {start: signature["Start#{name}"]&.to_f, end: signature["End#{name}"]&.to_f}.compact.presence
        }

        {
          kind: flare ? "decoy" : "noise",
          lifetime: (flare ? ammo["lifetime"] : chaff["volumeLifetime"])&.to_f,
          spawn_delay: chaff&.dig("volumeSpawnDelay")&.to_f,
          infrared: range.call("Infrared"),
          electromagnetic: range.call("Electromagnetic"),
          cross_section: range.call("CrossSection")
        }.compact
      end

      private def extract_ammo_damage(ammo)
        return if ammo.blank?

        bullet = ammo.dig("projectileParams", "BulletProjectileParams")
        return unless bullet.is_a?(Hash)

        impact = damage_amounts(bullet.dig("damage", "DamageInfo"))
        return impact if impact && impact.values.sum >= TOKEN_DAMAGE

        impact_blast(bullet) || impact
      end

      # What a round sets off when it hits. Every pellet is a round of its own.
      private def impact_blast(bullet)
        detonation = bullet.dig("detonationParams", "ProjectileDetonationParams")
        return unless detonation.is_a?(Hash) && detonation["explodeOnImpact"] == "1"

        # Rounded because two distortion guns carry a trace of energy here too.
        damage_amounts(detonation.dig("explosionParams", "damage", "DamageInfo"))&.transform_values { |amount| amount.round(3) }
      end

      private def damage_amounts(info)
        return unless info.is_a?(Hash)

        AMMO_DAMAGE_TYPES.transform_values { |attribute| info[attribute]&.to_f }.compact.presence
      end

      private def extract_ammo_penetration(ammo)
        return if ammo.blank?

        bullet = ammo.dig("projectileParams", "BulletProjectileParams")
        return if bullet.blank?

        max_thickness = bullet.dig("pierceabilityParams", "maxPenetrationThickness")&.to_f
        base_distance = bullet.dig("penetrationParams", "basePenetrationDistance")&.to_f

        {
          max_thickness:,
          base_distance:
        }.compact.presence
      end

      private def extract_weapon_heat(weapon_data)
        heat = weapon_data.dig("connectionParams", "simplifiedHeatParams", "SWeaponSimplifiedHeatParams")
        return if heat.blank?

        {
          overheat_temperature: heat["overheatTemperature"]&.to_f,
          cooling_per_second: heat["coolingPerSecond"]&.to_f,
          time_till_cooling_starts: heat["timeTillCoolingStarts"]&.to_f,
          overheat_fix_time: heat["overheatFixTime"]&.to_f
        }.compact
      end

      private def extract_beam_weapon_data(beam)
        damage_info = beam.dig("damagePerSecond", "DamageInfo")
        damage_per_second = if damage_info.present?
          {
            physical: damage_info["DamagePhysical"]&.to_f,
            energy: damage_info["DamageEnergy"]&.to_f,
            distortion: damage_info["DamageDistortion"]&.to_f,
            thermal: damage_info["DamageThermal"]&.to_f,
            biochemical: damage_info["DamageBiochemical"]&.to_f,
            stun: damage_info["DamageStun"]&.to_f
          }.compact.presence
        end

        {
          beam: true,
          damage_per_second:,
          heat_per_second: beam["heatPerSecond"]&.to_f,
          full_damage_range: beam["fullDamageRange"]&.to_f,
          zero_damage_range: beam["zeroDamageRange"]&.to_f
        }.compact
      end

      # A mining laser fires two beams: the fracturing one, whose power the
      # operator throttles down to `throttleMinimum` of full, and the extraction
      # one that pulls the fragments in. The laser's own modifiers are percent
      # changes to the rock's behaviour, as the game's own description of the
      # item prints them.
      private def extract_mining_laser_data(values, weapon_data)
        laser = values.dig("Components", "SEntityComponentMiningLaserParams")
        return if laser.blank?

        beams = Array.wrap(weapon_data.dig("fireActions", "SWeaponActionFireBeamParams"))
        fracture = beams.find { |beam| beam["hitType"] != "Extraction" }
        extraction = beams.find { |beam| beam["hitType"] == "Extraction" }
        fracture_power = beam_power(fracture)
        throttle_minimum = laser["throttleMinimum"]&.to_f

        {
          fracture_power_max: fracture_power,
          fracture_power_min: ((fracture_power * throttle_minimum).round(2) if fracture_power && throttle_minimum),
          extraction_power: beam_power(extraction),
          optimal_range: fracture&.dig("fullDamageRange")&.to_f,
          max_range: fracture&.dig("zeroDamageRange")&.to_f,
          charge_up_time: fracture&.dig("chargeUpTime")&.to_f,
          charge_down_time: fracture&.dig("chargeDownTime")&.to_f,
          module_slots: mining_module_slots(values).nonzero?,
          modifiers: extract_mining_modifiers(laser["miningLaserModifiers"], laser["filterParams"])
        }.compact
      end

      private def beam_power(beam)
        damage = beam&.dig("damagePerSecond", "DamageInfo")
        return if damage.blank?

        damage.values.sum(&:to_f).nonzero?
      end

      private def mining_module_slots(values)
        ports = Array.wrap(values.dig("Components", "SItemPortContainerComponentParams", "Ports", "SItemPortDef"))

        ports.count do |port|
          Array.wrap(port.dig("Types", "SItemPortDefTypes")).any? { |type| type["Type"] == "MiningModifier" }
        end
      end

      # A salvage modifier scales the head's scraping beam. A modifier that
      # scales nothing -- the tractor-side ones -- has nothing to report.
      private def extract_salvage_modifier_data(values)
        modifiers = Array.wrap(values.dig("Components", "EntityComponentAttachableModifierParams", "modifiers", "ItemWeaponModifiersParams"))
        salvage = modifiers.filter_map { |entry| entry.dig("weaponModifier", "weaponStats", "salvageModifier") }.first
        return if salvage.blank?

        data = {
          salvage_speed: salvage["salvageSpeedMultiplier"]&.to_f,
          radius: salvage["radiusMultiplier"]&.to_f,
          extraction_efficiency: salvage["extractionEfficiency"]&.to_f
        }.compact
        return if data.values.all? { |value| (value - 1).abs < 1e-9 }

        data.merge(salvage_modifier: true)
      end

      private def extract_salvage_controller_data(params)
        structural = params.dig("structuralParams", "SSalvageStructuralParams") || {}
        cargo = params.dig("cargoParams", "SSalvageCargoParams") || {}

        {
          heads: params["numSupportedSalvageHeads"]&.to_i,
          field_supporters_required: structural["numFieldSupportersRequired"]&.to_i,
          fracture: {
            min_radius: structural["minFracturableRadius"]&.to_f,
            max_radius: structural["maxFracturableRadius"]&.to_f,
            time_per_metre: structural["fractureTimePerRadiusMetre"]&.to_f
          }.compact.presence,
          disintegration: {
            max_radius: structural["maxDisintegratableRadius"]&.to_f,
            time_per_metre: structural["disintegrationTimePerRadiusMetre"]&.to_f,
            scu_per_cubic_metre: structural["disintegrationSCUPerCubicMetre"]&.to_f,
            resource: resource_name(structural["disintegrationResourceType"])
          }.compact.presence,
          # Lining the ship up with the wreck: the most it speeds the work and
          # raises the yield.
          field_alignment: {
            max_speed_multiplier: structural["fieldAlignmentMaxSpeedMultiplier"]&.to_f,
            max_yield_multiplier: structural["fieldAlignmentMaxYieldMultiplier"]&.to_f
          }.compact.presence,
          crates: {
            min_size: cargo["minCargoBoxSize"]&.to_i,
            max_size: cargo["maxCargoBoxSize"]&.to_i,
            fill_time_per_scu: cargo["boxFillingTimePerSCU"]&.to_f
          }.compact.presence,
          scraping_resource: resource_name(params.dig("scrapingParams", "SSalvageScrapingParams", "scrapingResourceType"))
        }.compact.presence&.merge(salvage_controller: true)
      end

      # A resource by its record, named as the game names it: what a salvage
      # controller scrapes or grinds a hull into.
      private def resource_name(ref)
        ref = value_or_nil(ref)
        return if ref.blank?

        @resource_names ||= begin
          root = Hash.from_xml(File.read("#{import_path}/resourcetypedatabase/resourcetypedatabase.records.xml")).values.first
          entries = root.is_a?(Hash) ? root.each_value.flat_map { |values| Array.wrap(values) }.select { |values| values.is_a?(Hash) } : []

          entries.each_with_object({}) do |values, names|
            names[values["__ref"]] = localize_name(values["displayName"]) if values["__ref"].present?
          end
        rescue Errno::ENOENT
          {}
        end

        @resource_names[ref]
      end

      # Tractor and towing beams are WeaponGun-shaped items with no projectile,
      # ammo or damage — every stat that matters sits on their tractor fire
      # action. Mirrors erkul's set: pull force and reach, the beam's handling,
      # the far stronger cargo-mode overrides, and (towing beams) the tow force
      # plus quantum-tow mass limit.
      private def extract_tractor_beam_data(tractor)
        rotation = tractor.dig("rotationParams")
        movement = tractor.dig("movementParams")
        cargo_mode = tractor.dig("attachDetachParams", "cargoModeOverrideParams")

        towing = tractor.dig("towingBeamParams", "SWeaponActionFireTractorBeamTowingParams")
        towing = towing.is_a?(Array) ? towing.first : towing

        {
          tractor_beam: true,
          min_force: tractor["minForce"]&.to_f,
          max_force: tractor["maxForce"]&.to_f,
          min_distance: tractor["minDistance"]&.to_f,
          max_distance: tractor["maxDistance"]&.to_f,
          full_strength_distance: tractor["fullStrengthDistance"]&.to_f,
          max_angle: tractor["maxAngle"]&.to_f,
          max_volume: tractor["maxVolume"]&.to_f,
          volume_force_coefficient: tractor["volumeForceCoefficient"]&.to_f,
          tether_break_time: tractor["tetherBreakTime"]&.to_f,
          heat_per_second: tractor["heatPerSecond"]&.to_f,
          rotation: {
            max_angular_velocity: rotation&.dig("maxAngularVelocity")&.to_f,
            degrees_per_action: rotation&.dig("degreesPerAction")&.to_f
          }.compact.presence,
          movement: {
            max_speed: movement&.dig("maxSpeed")&.to_f,
            max_acceleration: movement&.dig("maxAcceleration")&.to_f
          }.compact.presence,
          cargo_mode: {
            max_force: cargo_mode&.dig("maxForceOverride")&.to_f,
            min_distance: cargo_mode&.dig("minDistanceOverride")&.to_f,
            max_distance: cargo_mode&.dig("maxDistanceOverride")&.to_f,
            full_strength_distance: cargo_mode&.dig("fullStrengthDistanceOverride")&.to_f
          }.compact.presence,
          towing: {
            towing_force: towing&.dig("towingForce")&.to_f,
            towing_max_distance: towing&.dig("towingMaxDistance")&.to_f,
            towing_max_acceleration: towing&.dig("towingMaxAcceleration")&.to_f,
            quantum_tow_mass_limit: towing&.dig("quantumTowMassLimit")&.to_f
          }.compact.presence
        }.compact
      end

      # Index mapping from ScDataDumper: IR=0, EM=1, CS=2, dB=3 (disabled), RS=4
      RADAR_SIGNAL_INDEX = {ir: 0, em: 1, cs: 2, rs: 4}.freeze

      private def extract_radar_signatures(detections)
        return if detections.blank?

        result = {}
        RADAR_SIGNAL_INDEX.each do |type, i|
          entry = detections[i]
          next unless entry

          result[type] = {
            sensitivity: entry.dig("sensitivity")&.to_f,
            piercing: entry.dig("piercing")&.to_f,
            passive: flag(entry["permitPassiveDetection"]),
            active: flag(entry["permitActiveDetection"])
          }.compact
        end
        result.presence
      end

      # How much a radar's sensitivity shifts against particular kinds of
      # contact, one entry per modifier with every contact group it names. In
      # 4.10 each radar carries a single one, for ground vehicles -- which is
      # why they are so much harder to pick up than ships.
      private def extract_radar_contact_sensitivity(radar)
        Array.wrap(radar.dig("sensitivityModifiers", "SCItemRadarSensitivityModifier")).filter_map { |modifier|
          refs = Array.wrap(modifier.dig("modifierType", "SCItemRadarSensitivityModifierTypeContactGroups", "contactGroups", "Reference"))
            .filter_map { |reference| reference["value"] }
          addition = modifier["sensitivityAddition"]&.to_f
          next if addition.nil? || refs.empty?

          {
            sensitivity_addition: addition,
            contact_groups: refs.map { |ref| radar_contact_groups[ref] || ref }
          }
        }.presence
      end

      private def radar_contact_groups
        @radar_contact_groups ||= Dir.glob("#{import_path}/radarsystem/radarcontactgroups*.xml").each_with_object({}) do |file, groups|
          File.read(file).scan(/<RadarContactGroupEntry\.\S+ name="([^"]+)"[^>]*__ref="([^"]+)"/) do |name, ref|
            groups[ref] = name
          end
        end
      end

      # An articulated thruster swings its nozzle to vector thrust; a fixed one
      # carries the same block with `isFlex` off and its angles meaning nothing.
      private def extract_thruster_gimbal(gimbal)
        return if gimbal.blank? || gimbal["isFlex"] != "1"

        {
          min_pitch: gimbal.dig("pitchAxis", "angleMin")&.to_f,
          max_pitch: gimbal.dig("pitchAxis", "angleMax")&.to_f,
          min_yaw: gimbal.dig("yawAxis", "angleMin")&.to_f,
          max_yaw: gimbal.dig("yawAxis", "angleMax")&.to_f
        }.compact.presence
      end

      private def flag(value)
        return if value.nil?

        value == "1"
      end

      SHIELD_DAMAGE_TYPES = %i[physical energy distortion thermal biochemical stun].freeze

      private def extract_shield_damage_map(entries)
        return if entries.blank?

        entries.each_with_index.to_h do |entry, i|
          type = SHIELD_DAMAGE_TYPES[i] || :"type_#{i}"
          [type, {min: entry.dig("Min").to_f, max: entry.dig("Max").to_f}]
        end
      end

      private def extract_power_ranges(values)
        pr = values.dig("Components", "ItemResourceComponentParams", "states", "ItemResourceState")
        pr = pr.is_a?(Array) ? pr.first : pr
        pr = pr&.dig("powerRanges")
        return if pr.blank?

        %w[low medium high].each_with_object({}) do |level, hash|
          range = pr.dig(level)
          next unless range.is_a?(Hash)

          hash[level.to_sym] = {
            start: range["start"]&.to_f,
            modifier: range["modifier"]&.to_f
          }
        end.presence
      end

      # A component's passive EM/IR signature emission at full power, read from
      # the Online resource state. The sim
      # scales these by active power segments (and IR by the cooling ratio).
      private def extract_signature(values)
        state = values.dig("Components", "ItemResourceComponentParams", "states", "ItemResourceState")
        state = state.first if state.is_a?(Array)
        params = state&.dig("signatureParams")
        return if params.blank?

        {
          em: params.dig("EMSignature", "nominalSignature")&.to_f,
          ir: params.dig("IRSignature", "nominalSignature")&.to_f
        }.compact.presence
      end

      private def parse_inventory(key, values)
        type = if values.dig("inventoryType", "InventoryOpenContainerType").present?
          "CargoGrid"
        elsif values.dig("inventoryType", "InventoryClosedContainerType").present?
          "PersonalStorage"
        else
          "Unknown"
        end

        return if type == :unknown

        raw_data = {
          key:,
          ref: value_or_nil(values.dig("__ref")),
          category: :inventory,
          type:
        }

        type_data = {}

        if type == "CargoGrid"
          if values.dig("interiorDimensions", "x").present?
            x = values.dig("interiorDimensions", "x").to_f
            y = values.dig("interiorDimensions", "y").to_f
            z = values.dig("interiorDimensions", "z").to_f

            type_data[:dimensions] = extract_dimensions(x, y, z)
            type_data[:capacity] = scu_for_dimensions(x, y, z)&.to_i
            type_data[:max_container_size] = max_container_size(x, y, z)
          end

          if values.dig("inventoryType", "InventoryOpenContainerType", "minPermittedItemSize", "x").present?
            x = values.dig("inventoryType", "InventoryOpenContainerType", "minPermittedItemSize", "x").to_f
            y = values.dig("inventoryType", "InventoryOpenContainerType", "minPermittedItemSize", "y").to_f
            z = values.dig("inventoryType", "InventoryOpenContainerType", "minPermittedItemSize", "z").to_f

            type_data[:limits] ||= {}
            type_data[:limits][:min] = {
              dimensions: extract_dimensions(x, y, z),
              capacity: scu_for_dimensions(x, y, z)&.to_i
            }
          end

          if values.dig("inventoryType", "InventoryOpenContainerType", "maxPermittedItemSize", "x").present?
            x = values.dig("inventoryType", "InventoryOpenContainerType", "maxPermittedItemSize", "x").to_f
            y = values.dig("inventoryType", "InventoryOpenContainerType", "maxPermittedItemSize", "y").to_f
            z = values.dig("inventoryType", "InventoryOpenContainerType", "maxPermittedItemSize", "z").to_f

            if x > 0 && y > 0 && z > 0
              type_data[:limits] ||= {}
              type_data[:limits][:max] = {
                dimensions: extract_dimensions(x, y, z),
                capacity: scu_for_dimensions(x, y, z)&.to_i
              }
            end
          end
        end

        if type == "PersonalStorage"
          capacity = values.dig("inventoryType", "InventoryClosedContainerType", "capacity")
          type_data[:storage] = if capacity.dig("SStandardCargoUnit").present?
            capacity.dig("SStandardCargoUnit", "standardCargoUnits").to_f
          elsif capacity.dig("SMicroCargoUnit").present?
            capacity.dig("SMicroCargoUnit", "microSCU").to_f / 1_000_000
          elsif capacity.dig("SCentiCargoUnit").present?
            capacity.dig("SCentiCargoUnit", "centiSCU").to_f / 100
          end
        end

        raw_data[:type_data] = type_data if type_data.present?

        raw_data
      end

      private def extract_dimensions(x, y, z)
        {
          x:,
          y:,
          z:
        }
      end

      private def scu_for_dimensions(x, y, z)
        [
          [x, y, z].reduce(:*), # x * y * z
          SCU_DIMENSIONS**3
        ].reduce(:/)
      end

      private def max_container_size(x, y, z)
        CARGO_CONTAINER_DIMENSIONS.find do |container_dimensions|
          container_x = container_dimensions.dig(:dimensions, :x)
          container_y = container_dimensions.dig(:dimensions, :y)
          container_z = container_dimensions.dig(:dimensions, :z)

          (container_x <= x && container_y <= y && container_z <= z) ||
            (container_x <= y && container_y <= x && container_z <= z)
        end
      end

      # The cone a gun's shots scatter into, in degrees: it opens from `min`
      # by `first_attack` on the first shot and `attack` on each one after,
      # up to `max`, and closes again at `decay` per second once firing stops.
      private def extract_weapon_spread(fire_action)
        spread = fire_action&.dig("launchParams", "SProjectileLauncher", "spreadParams")
        return unless spread.is_a?(Hash)

        {
          min: spread["min"]&.to_f,
          max: spread["max"]&.to_f,
          first_attack: spread["firstAttack"]&.to_f,
          attack: spread["attack"]&.to_f,
          decay: spread["decay"]&.to_f
        }.compact.presence
      end

      FIRE_ACTION_TYPES = %w[
        SWeaponActionFireSingleParams
        SWeaponActionSequenceParams
        SWeaponActionFireRapidParams
        SWeaponActionFireChargedParams
        SWeaponActionFireBeamParams
      ].freeze

      private def extract_fire_actions(weapon_data)
        fire_actions_data = weapon_data.dig("fireActions")
        return if fire_actions_data.blank?

        # Sequence weapons wrap a nested fire action inside sequenceEntries
        seq = fire_actions_data.dig("SWeaponActionSequenceParams")
        if seq.present?
          seq = seq.is_a?(Array) ? seq.first : seq
          entry = seq.dig("sequenceEntries", "SWeaponSequenceEntryParams")
          entry = entry.is_a?(Array) ? entry.first : entry
          nested = entry&.dig("weaponAction")
          if nested.is_a?(Hash)
            nested.each_value do |v|
              return v if v.is_a?(Hash) && v.key?("fireRate")
            end
          end
        end

        # Charged weapons wrap a nested fire action
        charged = fire_actions_data.dig("SWeaponActionFireChargedParams")
        if charged.present?
          charged = charged.is_a?(Array) ? charged.first : charged
          nested = charged.dig("weaponAction")
          if nested.is_a?(Hash)
            nested.each_value do |v|
              return v if v.is_a?(Hash) && v.key?("fireRate")
            end
          end
        end

        FIRE_ACTION_TYPES.each do |type|
          result = fire_actions_data.dig(type)
          return result if result.present?
        end

        nil
      end

      private def extract_resource_generation(values, resource_name)
        irc = values.dig("Components", "ItemResourceComponentParams")
        return if irc.blank?

        states = irc.dig("states", "ItemResourceState")
        states = [states] if states.is_a?(Hash)
        return if states.blank?

        states.each do |state|
          deltas = state.dig("deltas")
          next if deltas.blank?

          %w[ItemResourceDeltaConversion ItemResourceDeltaGeneration].each do |delta_type|
            delta = deltas.dig(delta_type)
            next if delta.blank?

            delta = [delta] if delta.is_a?(Hash)
            delta.each do |d|
              gen = d.dig("generation")
              next if gen.blank? || gen.dig("resource") != resource_name

              amount = gen.dig("resourceAmountPerSecond")
              next if amount.blank?

              units = amount.dig("SStandardResourceUnit", "standardResourceUnits") ||
                amount.dig("SPowerSegmentResourceUnit", "units")
              return units.to_f if units.present?
            end
          end
        end

        nil
      end

      # Both plain consumers (`ItemResourceDeltaConsumption`, e.g. weapons) and
      # converters (`ItemResourceDeltaConversion`, e.g. shields/coolers/radar,
      # which turn Power into their output) declare a `consumption` flow. The
      # amount is a `SStandardResourceUnit` for standard-unit consumers or a
      # `SPowerSegmentResourceUnit` for segment-based components — both are the
      # component's power units.
      RESOURCE_DELTA_KEYS = %w[
        ItemResourceDeltaConsumption
        ItemResourceDeltaConversion
      ].freeze

      private def extract_resource_consumption(values, resource_name)
        each_resource_consumption(values, resource_name) { |units, _fraction| return units }
        nil
      end

      # The `minimumConsumptionFraction` of a component's Power flow — the share
      # that must stay powered, sizing the critical allocation block.
      private def extract_power_minimum_fraction(values)
        each_resource_consumption(values, "Power") do |_units, fraction|
          return fraction if fraction.present?
        end
        nil
      end

      private def each_resource_consumption(values, resource_name)
        irc = values.dig("Components", "ItemResourceComponentParams")
        return if irc.blank?

        states = irc.dig("states", "ItemResourceState")
        states = [states] if states.is_a?(Hash)
        return if states.blank?

        states.each do |state|
          deltas = state.dig("deltas")
          next if deltas.blank?

          RESOURCE_DELTA_KEYS.each do |delta_key|
            delta = deltas.dig(delta_key)
            next if delta.blank?

            delta = [delta] if delta.is_a?(Hash)
            delta.each do |d|
              consumption = d.dig("consumption")
              next if consumption.blank? || consumption.dig("resource") != resource_name

              amount = consumption.dig("resourceAmountPerSecond")
              next if amount.blank?

              units = amount.dig("SStandardResourceUnit", "standardResourceUnits") ||
                amount.dig("SPowerSegmentResourceUnit", "units") ||
                amount.dig("SStandardCargoUnit", "standardCargoUnits") ||
                amount.dig("SMicroResourceUnit", "microResourceUnits")
              next if units.blank?

              yield units.to_f, d.dig("minimumConsumptionFraction")&.to_f
            end
          end
        end

        nil
      end
    end
  end
end
