module ScData
  module Loader
    class ModelsLoader < ::ScData::Loader::BaseLoader
      # Which axis of the export's bounding box is the length, the beam and the
      # height. `maxBoundingBoxSize` in the entity record carries three correct
      # magnitudes but no consistent convention for which is which -- it depends on
      # how the model was authored -- so the default below is wrong for a handful
      # of ships. Measured over 1031 ship entities, its largest value sits on `y`
      # for 829, on `x` for 174 and on `z` for 28.
      #
      # It cannot be derived from the export: item-port positions give a reliable
      # forward axis but do not share the bounding box's frame, the signature
      # cross-section correlates with nothing, and the meshes that would settle it
      # are assembled from dozens of parts and are not exported at all.
      #
      # So it is curated, and read off the orthographic renders instead. Those
      # share their edges -- from above a ship is length x beam, from the side
      # length x height -- which both validates the crop and gives the true
      # proportions. Each entry below is the permutation whose proportions match
      # the render; the ship matrix plays no part, which matters because it is
      # itself wrong for several of them.
      #
      # A permutation reflects how the model was authored, so it holds across
      # patches while the measurements keep coming from the game files. Ships not
      # listed use the default.
      AXIS_ORDER = {
        "drak_caterpillar" => %i[z x y],
        "crus_starlifter_m2" => %i[x y z],
        "crus_starlifter_a2" => %i[x y z],
        "crus_starlifter_c2" => %i[x y z],
        "crus_star_runner" => %i[x y z],
        "gama_tyilui" => %i[x y z],
        "rsi_scorpius" => %i[x y z],
        "rsi_scorpius_antares" => %i[x y z],
        "rsi_hermes" => %i[x y z],
        "tmbl_cyclone" => %i[x y z],
        "xian_nox" => %i[z x y],
        "xian_nox_kue" => %i[z x y],
        "tmbl_storm_aa" => %i[x y z]
      }.freeze

      DEFAULT_AXIS_ORDER = %i[y x z].freeze

      # The export's `career` in the ship matrix's vocabulary. Agrees with what the
      # matrix says on most ships the two share; the matrix has no word for a
      # capital ship, a gunship or a snub fighter and files them all under combat.
      CLASSIFICATIONS = {
        "Combat" => "combat",
        "Capital Ship" => "combat",
        "Destroyer" => "combat",
        "Gunship" => "combat",
        "Snub Fighter" => "combat",
        "Transporter" => "transport",
        "Transport" => "transport",
        "Exploration" => "exploration",
        "Multi-Role" => "multi",
        "Support" => "support",
        "Industrial" => "industrial",
        "Competition" => "competition",
        "Ground" => "ground"
      }.freeze

      # The export's item size in ours, where the two agree. Measured against the
      # catalogue: 2 is small on 78 of 82 ships, 5 large on 19 of 23 -- the other
      # four are medium only on flight dimensions, and need a large pad landed --
      # and 6 capital on all six. 1 does not tell a snub from a small ship, and 3
      # and 4 each straddle two of ours, so those stay for an admin.
      SIZES = {"2" => "small", "5" => "large", "6" => "capital"}.freeze

      # What CIG writes where a string is not filled in yet: "<= PLACEHOLDER =>",
      # "<= UNINITIALIZED =>", "<-=MISSING=->".
      UNFILLED = /\A<[-=]/

      # "Manufacturer: RSI\nFocus: Medium Freight / Gunship\n\n" heads every
      # description, and the ship page shows both already.
      DESCRIPTION_HEADER = /\A(?:(?:Manufacturer|Focus):[^\n]*(?:\n|\z))+\s*/

      def all
        loaded = []

        # Every model whose file this build ships, asked of the tree rather than
        # of a stored flag: writing that flag is what made "is it in the game"
        # answerable only for whichever environment loaded last.
        # Command modules first: a ship takes its module's seats as positions,
        # and a seat not yet in this build reads as one the build dropped.
        command_modules = Model.where(id: Model.select(:command_module_id))
        @progress&.total = Model.count
        [command_modules, Model.where.not(id: command_modules.select(:id))].each do |scope|
          scope.find_each do |model|
            loaded << model.id if parsed?(model) && load_model(model)
            @progress&.advance
          end
        end

        # A ship that only now found its module, on the load that first links
        # them, gets its seats once the module is in.
        Model.where(id: loaded).where.not(command_module_id: nil).find_each do |model|
          ModelPosition.generate_for_model!(model)
        end

        # A model the export dropped loses its current build and keeps the row --
        # which is now also what makes `in_game?` false for it. A hangar entry
        # pointing at a retired ship still has to resolve, so the row stays.
        # Only a re-load of the same build finds anything here: a new build has no
        # rows for a ship it dropped in the first place.
        retire_absent_models(loaded)

        load_landing_services

        prune_builds(ModelBuild)

        # Hardpoint builds are pruned here rather than in each loader that
        # writes them: `prune_builds` is global to an environment, and this
        # loader writes the bulk of them -- 15,138 model-parented slots and
        # 3,617 nested ones against the items loader's 3,789. The module loader
        # runs after this and writes 22, which the next run prunes; at three
        # retained builds that is harmless.
        prune_builds(HardpointBuild)

        resave_hardpoints(Hardpoint.all)
      end

      def one(model)
        # A model whose file this build does not ship loses its current build, as
        # it does in `all`, and so does its game-file loadout -- otherwise a ship
        # repointed at a missing file keeps showing the ports of the one it left.
        retire_model(model) unless load_model(model.reload)

        resave_hardpoints(model.hardpoints)
      end

      # A slot's stack key and a turret's group read its children, which are
      # written after it, so a pass once the whole loadout is written settles
      # both -- under this load's build, on the row and on that build's copy.
      private def resave_hardpoints(scope)
        ::ScData::Source.with(source) do
          scope.find_each do |hardpoint|
            hardpoint.carried_components = hardpoint.carried_components_in(source) if ::Hardpoint::CARRIER_TYPES.include?(hardpoint.component&.component_type)
            hardpoint.save
            next unless hardpoint.saved_changes?

            hardpoint.builds.find_by(environment: sc_environment, version: sc_version)
              &.update!(HardpointBuild.facts_from(hardpoint))
          end
        end
      end

      def load_model(model)
        model_data = load_model_data(model.sc_data_identifier)

        return if model_data.blank?

        update_loadout(model, model_data)

        model.reload

        assign_command_module(model, model_data)
        ::ModuleHardpoint.fill_missing_slots(model, source:)

        ModelPosition.generate_for_model!(model)

        update_params = {}

        # Computed here because they read the loadout `update_loadout` just wrote.
        update_params[:fuel_consumption] = model.fuel_consumption_from_hardpoints(source)
        update_params.merge!(model.accelerations_from_hardpoints(source, mass: model_data["mass"] || model.read_attribute(:mass)))

        update_params = update_metrics(model, model_data, update_params)
        update_params = update_personal_inventory(model_data, update_params)
        update_params = update_interior(model_data, update_params)
        update_params[:ejection_seats] = model_data["ejection_seats"]
        update_params[:fabricator] = model_data["fabricator"]
        # This build's slots, not every game-file slot the model has ever had.
        # Before the cleanup stopped destroying, those were the same set; now a
        # port a build dropped keeps its row, and six derived facts below --
        # cargo holds, three kinds of fuel tank, the refuel boom and the speeds
        # -- would go on counting it.
        #
        # `source` rather than the ambient one: a loader can be pointed at an
        # environment by setting `sc_environment`, without `ScData::Source.with`
        # around it.
        hardpoints = model.hardpoints.in_build(source)
        # Written even when empty, so a reload of the same build drops the holds
        # an earlier load of it recorded.
        update_params[:cargo_holds] = extract_cargo_holds(hardpoints).presence
        update_params = update_quantum_fuel_tanks(hardpoints, update_params)
        update_params = update_hydrogen_fuel_tanks(hardpoints, update_params)
        update_params = update_external_fuel_tanks(hardpoints, update_params)
        update_params = update_storage_containers(model, hardpoints, update_params)
        update_params = update_refuel_boom(hardpoints, update_params)
        update_params = update_speeds(hardpoints, update_params)
        update_params = update_ground_speeds(model_data, update_params)
        update_params = fill_identity_gaps(model, model_data, update_params)

        # A ship the build ships is flying, and this is where that used to be
        # recorded -- alongside the flag, on the transition into the game. The
        # transition is now "it had no build for this source before this load",
        # which is the same moment said in terms of what is actually true.
        update_params[:production_status] = "flight-ready" if model.build.blank?

        # The patch a ship arrived with. Live only, because a ptu build is a
        # preview of a patch rather than the patch, and only for a ship no live
        # build has described yet: one that was already there when builds
        # started being kept arrived at some unknown point before.
        update_params[:first_seen_version] = sc_version if first_live_build?(model)

        # Dual-write, the build first: saving the model broadcasts its payload,
        # which reads the build, so the build has to be what it says by then.
        # One transaction, so a model that fails validation does not leave its
        # build holding facts the model and the change log never got. Built
        # from `update_params` before the reason is merged in: `update_reason`
        # is an `attr_accessor` on Model for paper_trail's meta, not a column,
        # so it has nowhere to land on the build.
        build = ::Model.transaction do
          build_params = update_params.slice(*ModelBuild::FACTS)
            .merge(cargo: model.cargo_holds_capacity(update_params[:cargo_holds]))

          apply_build(model, build_params).tap do
            apply(model, update_params.merge(update_reason: :sc_data_loader))
          end
        end

        # Recorded now because the build it is measured against is pruned after
        # three patches. Waiting until someone asks means there is nothing left
        # to compare.
        ModelBuildChange.record!(build)

        build
      end

      private def assign_command_module(model, model_data)
        key = model_data["command_module"]
        command_module = Model.find_by(sc_key: key.downcase) if key.present?

        model.update_column(:command_module_id, command_module&.id) if model.command_module_id != command_module&.id
      end

      # Whether this build ships a file for the model, which is what a build row
      # comes to express once one is written.
      # A first load of an empty catalogue describes every ship for the first
      # time, which says when the catalogue started rather than when any ship
      # arrived -- so a ship counts as new only once an earlier live build is
      # there to have not described it.
      private def first_live_build?(model)
        return false unless sc_environment == "live"
        return false if model.first_seen_version.present?
        return false if model.builds.where(environment: "live").where.not(version: sc_version).exists?

        ModelBuild.where(environment: "live").where.not(version: sc_version).exists?
      end

      private def parsed?(model)
        identifier = model.sc_data_identifier
        return false if identifier.blank?

        export_path.join("models", "#{identifier}.json").exist?
      end

      # Guarded like `retire_absent_builds`: a run that loaded nothing must not
      # sweep the whole catalogue.
      #
      # A ship still holding ports in this build counts too, build or not: its
      # ports are written before its build, so a load that failed in between
      # leaves them behind.
      private def retire_absent_models(loaded)
        return if loaded.blank?

        with_build = ModelBuild.current(source).select(:model_id)
        with_ports = Hardpoint.where(parent_type: "Model", source: :game_files)
          .where(id: HardpointBuild.current(source).select(:hardpoint_id))
          .select(:parent_id)

        Model.where(id: with_build).or(Model.where(id: with_ports)).where.not(id: loaded)
          .find_each { |model| retire_model(model) }
      end

      # The rows stay, like everything a build drops; only this build's say
      # about them goes. The matrix's ports come from no build and are untouched.
      private def retire_model(model)
        ModelBuild.current(source).where(model_id: model.id).delete_all

        ids = []
        level = model.hardpoints.where(source: :game_files).pluck(:id)
        while level.any?
          ids.concat(level)
          level = Hardpoint.where(parent_type: "Hardpoint", parent_id: level, source: :game_files).pluck(:id)
        end

        HardpointBuild.current(source).where(hardpoint_id: ids).delete_all
      end

      private def load_model_data(sc_data_identifier)
        load_item("models/#{sc_data_identifier}")
      end

      # Each area keyed by its container and name, which is what an admin's name
      # for it hangs off, with the extent of its boxes along their own axes. An
      # area's rotation is not applied, so this is its size, not its footprint
      # on the ship: the Tyilui's are tilted, and none is turned on its side.
      private def servicing_areas(model_data)
        Array.wrap(model_data["servicing_areas"]).filter_map do |area|
          boxes = Array.wrap(area["shapes"]).select do |shape|
            shape["type"] == "Box" && [shape["boxMin"], shape["boxMax"]].all? { |corner| corner.is_a?(Array) && corner.size == 3 }
          end
          next if boxes.empty?

          min = (0..2).map { |axis| boxes.map { |box| box["boxMin"][axis].to_f }.min }
          max = (0..2).map { |axis| boxes.map { |box| box["boxMax"][axis].to_f }.max }
          width, length, height = min.zip(max).map { |low, high| (high - low).round(2) }

          {key: "#{area["container"]}##{area["name"]}", name: area["name"], width:, length:, height:}
        end.presence
      end

      # The icon the game shows for each service, the same on every ship.
      private def load_landing_services
        Hash(load_item("landing_services")).each do |key, icon|
          next unless ModelBuild::LANDING_SERVICES.include?(key)

          attach_icon(LandingService.find_or_create_by!(key:), :icon, icon)
        end
      end

      private def update_metrics(model, model_data, update_params)
        update_params[:mass] = model_data.dig("mass")&.to_f
        update_params[:hull_health] = model_data.dig("hull_health")&.to_f
        update_params[:hull_parts] = model_data.dig("hull_parts")
        update_params[:hull_doors] = extract_hull_doors(model_data)
        update_params[:weapon_pool_size] = model_data.dig("weapon_pool_size")
        update_params[:weapon_regen_modifier] = model_data.dig("weapon_regen_modifier")
        update_params[:landing_services] = model_data["landing_services"].presence
        update_params[:servicing_areas] = servicing_areas(model_data)
        update_params[:signature_cross_section] = model_data.dig("signature_cross_section")
        update_params[:insurance] = insurance(model_data)
        update_params[:penetration_multipliers] = model_data["penetration_multipliers"].presence
        update_params.merge!(dimensions(model, model_data))
        update_params[:ground] = model_data.dig("ground") || false

        # A ship with no crew has nothing to say rather than zero, so the column
        # keeps what it had.
        crew = model_data["min_crew"].to_i
        update_params[:crew] = crew if crew.positive?

        update_params
      end

      # Nothing unless the build states all three: a ship without insurance would
      # otherwise read as one that is claimed at once and for free.
      private def insurance(model_data)
        stated = Hash(model_data["insurance"])
          .slice("base_wait_time_minutes", "mandatory_wait_time_minutes", "base_expediting_fee")
          .compact_blank
        return unless stated.size == 3

        {
          claim_minutes: stated["base_wait_time_minutes"].to_f,
          expedited_claim_minutes: stated["mandatory_wait_time_minutes"].to_f,
          expedite_fee: stated["base_expediting_fee"].to_f
        }
      end

      # Only the ship matrix fills these in, so a ship it does not list has none of
      # them. The export says each one too; it takes over only where nothing else
      # has, because an admin may have curated any of them.
      #
      # These are the ship's own columns rather than a build's, so only the
      # environment readers get by default writes them.
      private def fill_identity_gaps(model, model_data, update_params)
        return update_params unless default_environment?

        gaps = {
          classification: model_data["ground"] ? "ground" : CLASSIFICATIONS[model_data["career"]],
          size: model_data["ground"] ? ::Model::VEHICLE_SIZE : SIZES[model_data["size"].to_s],
          description: filled(model_data["description"].to_s.gsub('\\n', "\n").sub(DESCRIPTION_HEADER, "").strip)
        }

        gaps.each do |attribute, value|
          current = model.read_attribute(attribute)
          update_params[attribute] = value if value.present? && current.blank?
        end

        fill_foci_gap(model, filled(model_data["role"]), update_params)
      end

      # The role as the export words it, kept whatever happens to the keys, so
      # an admin can see what they were picked from.
      private def fill_foci_gap(model, role, update_params)
        update_params[:sc_role] = role

        mapped = ::Models::FocusMapping.call(role)
        if mapped.unknown.any?
          Rails.logger.warn("ScData::Loader::ModelsLoader: #{model.name} has a role we cannot place: #{mapped.unknown.join(", ")}")
        end

        update_params[:foci] = mapped.foci if model.foci.empty? && mapped.foci.any?
        update_params[:stealth] = true if mapped.stealth && model.foci.empty?

        update_params
      end

      private def filled(value)
        value.presence unless UNFILLED.match?(value.to_s)
      end

      private def dimensions(model, model_data)
        order = AXIS_ORDER.fetch(model.sc_data_identifier, DEFAULT_AXIS_ORDER)
        metrics = model_data["metrics"] || {}

        {
          sc_length: metrics[order[0].to_s]&.to_f,
          sc_beam: metrics[order[1].to_s]&.to_f,
          sc_height: metrics[order[2].to_s]&.to_f
        }
      end

      # The ship's own storage container, which the vehicle entity points at
      # directly rather than hanging off a hardpoint the way cargo grids do.
      private def update_personal_inventory(model_data, update_params)
        ref = model_data["inventory_container_ref"]

        return update_params if ref.blank?

        storage = personal_storage_index[ref]

        return update_params if storage.blank?

        update_params[:personal_inventory] = storage

        update_params
      end

      # Same reason as door_health_index: load_items parses every item file, so
      # index the containers once instead of once per model.
      private def personal_storage_index
        @personal_storage_index ||= load_items("items").each_with_object({}) do |item, index|
          next unless item[:type] == "PersonalStorage"
          next if item[:ref].blank?

          storage = item.dig(:type_data, :storage).to_f
          next unless storage.positive?

          index[item[:ref]] = storage
        end
      end

      # Breakable interior doors, which erkul shows as an area of their own. They
      # are not hull parts: the vehicle XML lists them as `class="ItemPort"`
      # entries, so collect_hull_parts skips them, and their health lives on the
      # door item rather than the geometry. Kept out of hull_health for the same
      # reason erkul separates them — shooting a door does not damage the hull.
      private def extract_hull_doors(model_data)
        doors = (model_data["loadout"] || []).filter_map do |entry|
          health = door_health_index[entry["ref"]] ||
            door_health_index[entry["key"]&.downcase]

          next if health.blank?

          {name: entry["name"], health: health}
        end

        doors.presence
      end

      # load_items globs and parses every item file, so index the doors once
      # rather than looking each one up per model.
      private def door_health_index
        @door_health_index ||= load_items("items").each_with_object({}) do |item, index|
          next unless item[:category] == "doors"

          health = item.dig(:durability, :health).to_f
          next unless health.positive?

          index[item[:ref]] = health if item[:ref].present?
          index[item[:key]&.downcase] = health if item[:key].present?
        end
      end

      private def update_quantum_fuel_tanks(hardpoints, update_params)
        fuel_tanks = extract_type_data(hardpoints, "QuantumFuelTank")

        return update_params if fuel_tanks.blank?

        update_params[:quantum_fuel_tanks] = fuel_tanks

        update_params
      end

      private def update_hydrogen_fuel_tanks(hardpoints, update_params)
        fuel_tanks = extract_type_data(hardpoints, "FuelTank")

        return update_params if fuel_tanks.blank?

        update_params[:hydrogen_fuel_tanks] = fuel_tanks

        update_params
      end

      private def update_external_fuel_tanks(hardpoints, update_params)
        fuel_tanks = extract_named_type_data(hardpoints, "ExternalFuelTank")

        return update_params if fuel_tanks.blank?

        update_params[:external_fuel_tanks] = fuel_tanks

        update_params
      end

      # What the ship's rooms hold, nil for anything they place none of. Written
      # every load, so a build that drops it clears it.
      private def update_interior(model_data, update_params)
        interior = model_data["interior"] || {}

        ModelBuild::INTERIOR_FACTS.each { |fact| update_params[fact] = interior[fact.to_s].presence }

        update_params
      end

      # Ore pods and salvage storage, apart from cargo: what they hold is not
      # cargo space. A `Container` counts as ore only where the hardpoint list
      # files it as an ore pod, so the figure and the list agree: a Raft's cargo
      # pod is a `Container` too. Only where something can be held, and the
      # ROC's pods name their volume `storage` rather than `capacity`.
      STORAGE_CONTAINER_KINDS = {"Container" => "ore", "SalvageInternalStorage" => "salvage"}.freeze

      private def update_storage_containers(model, hardpoints, update_params)
        containers = STORAGE_CONTAINER_KINDS.flat_map do |component_type, kind|
          extract_named_type_data(hardpoints, component_type) { |hardpoint| kind != "ore" || hardpoint.ore_pod? }.filter_map do |container|
            capacity = (container["capacity"] || container["storage"]).to_f
            next unless capacity.positive?

            container.except("storage").merge("capacity" => capacity, "kind" => kind)
          end
        end

        # Nothing for a ship that never had any, but cleared for one whose
        # build has dropped them.
        return update_params if containers.blank? && model.storage_containers.blank?

        update_params[:storage_containers] = containers

        update_params
      end

      private def update_refuel_boom(hardpoints, update_params)
        boom = extract_refuel_boom(hardpoints)

        return update_params if boom.blank?

        update_params[:refuel_boom] = boom

        update_params
      end

      private def extract_refuel_boom(hardpoints)
        hardpoints.each do |hardpoint|
          next if hardpoint.component&.category != "refuel_boom"
          next if hardpoint.component&.component_type != "ToolArm"

          nozzle = hardpoint.hardpoints.includes(:component).find do |sub|
            sub.component&.component_type == "DockingCollar"
          end

          nozzle_data = nozzle&.component&.type_data || {}

          return {
            "arm_name" => hardpoint.component.name,
            "arm_size" => hardpoint.component.size,
            "nozzle_name" => nozzle&.component&.name,
            "nozzle_size" => nozzle&.component&.size,
            "capture_radius" => nozzle_data["capture_radius"],
            "fuel_flow_rate" => nozzle_data["fuel_flow_rate"],
            "quantum_fuel_flow_rate" => nozzle_data["quantum_fuel_flow_rate"]
          }.compact
        end

        nil
      end

      private def update_speeds(hardpoints, update_params)
        ifcs = extract_type_data(hardpoints, "FlightController")

        ifcs = ifcs.first if ifcs.is_a?(Array)

        return update_params if ifcs.blank?

        update_params[:scm_speed] = ifcs.dig("scm_speed").to_f if ifcs.dig("scm_speed").present?
        update_params[:scm_speed_boosted] = ifcs.dig("scm_speed_boosted").to_f if ifcs.dig("scm_speed_boosted").present?
        update_params[:reverse_speed_boosted] = ifcs.dig("reverse_speed_boosted").to_f if ifcs.dig("reverse_speed_boosted").present?
        update_params[:max_speed] = ifcs.dig("max_speed").to_f if ifcs.dig("max_speed").present?
        update_params[:pitch] = ifcs.dig("angular_velocity", "pitch").to_f if ifcs.dig("angular_velocity", "pitch").present?
        update_params[:pitch_boosted] = ifcs.dig("boosted_angular_velocity", "pitch").to_f if ifcs.dig("boosted_angular_velocity", "pitch").present?
        update_params[:yaw] = ifcs.dig("angular_velocity", "yaw").to_f if ifcs.dig("angular_velocity", "yaw").present?
        update_params[:yaw_boosted] = ifcs.dig("boosted_angular_velocity", "yaw").to_f if ifcs.dig("boosted_angular_velocity", "yaw").present?
        update_params[:roll] = ifcs.dig("angular_velocity", "roll").to_f if ifcs.dig("angular_velocity", "roll").present?
        update_params[:roll_boosted] = ifcs.dig("boosted_angular_velocity", "roll").to_f if ifcs.dig("boosted_angular_velocity", "roll").present?

        update_params
      end

      # Ground vehicles have no FlightController to read speeds off, so the
      # parser takes them straight from the vehicle definition. Only the
      # vehicles that declare a `Handling/Power` block get reverse speed and
      # acceleration; the rest have a top speed and nothing else.
      private def update_ground_speeds(model_data, update_params)
        speeds = model_data.dig("speeds")

        return update_params if speeds.blank?

        update_params[:ground_max_speed] = speeds.dig("max").to_f if speeds.dig("max").present?
        update_params[:ground_reverse_speed] = speeds.dig("reverse").to_f if speeds.dig("reverse").present?
        update_params[:ground_acceleration] = speeds.dig("acceleration").to_f if speeds.dig("acceleration").present?
        update_params[:ground_deceleration] = speeds.dig("decceleration").to_f if speeds.dig("decceleration").present?

        update_params
      end
    end
  end
end
