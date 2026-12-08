module ScData
  module Parser
    # The ores players mine, the rocks they come in and where those rocks spawn.
    #
    # Nothing links a body to its rocks directly. A body's provider preset lists
    # harvestables, a harvestable names the entity it spawns, and the entity's
    # mineable params name the composition -- the rock type with its mix of ores.
    # A rock is only written if that chain reaches it, so compositions the game
    # keeps but never spawns stay out.
    class MiningParser < ScData::Parser::BaseParser
      include ScData::Parser::ResourceDatabase

      ELEMENTS_PATH = "mining/mineableelements"
      COMPOSITIONS_PATH = "mining/rockcompositionpresets"
      ENTITIES_PATH = "entities/mineable"
      HARVESTABLES_PATH = "harvestable/harvestablepresets"
      PROVIDERS_PATH = "harvestable/providerpresets"

      # Written by the exporter from the rock geometry in `Data.p4k`, which the
      # raw tree does not carry: the physics volume of every shape a mineable
      # entity can spawn as, and the presets that spawn it with their scale.
      # Exports before it existed have no file, and their rocks no size.
      MINEABLES_FILE = "derived/mineables.json"

      # The exporter reads a few crystal shapes as next to nothing (0.003 at
      # most) where the smallest real hand rock is 0.105. Those are unread,
      # not tiny, and a range counting them would reach down to zero.
      MIN_VOLUME = 0.01

      # Every mineable entity inherits the same three tagged asteroid shapes
      # from its template, hand and vehicle rocks included, where they would
      # make a ROC rock of 150 SCU. They are what an asteroid field spawns, so
      # only a rock filed under asteroid mining counts them; every rock counts
      # its own untagged shape.
      ASTEROID_TAG = /\AAsteroid\d+\z/

      # What a rock holds that is not ore weighs as much as water.
      INERT_DENSITY = 1.0

      ORES_FOLDER = "ores"
      DEPOSITS_FOLDER = "deposits"

      # Which tool a rock is mined with is set by the global params its entity
      # uses. The FPS obstacle and organic params cover rocks that block caves
      # and plants, neither of which is mined for ore.
      CATEGORIES = {
        "MiningGlobalParamsShip" => "ship",
        "MiningGlobalParamsGroundVehicle" => "vehicle",
        "MiningGlobalParamsFPS" => "hand"
      }.freeze

      # A provider groups its harvestables by what gathers them; plants and
      # salvage share the same presets as rocks.
      MINING_GROUPS = %w[SpaceShip_Mineables GroundVehicle_Mineables FPS_Mineables].freeze

      PROVIDER_PREFIX = "hpp_"

      # Ship rocks are filed by where they spawn; hand and vehicle rocks are not.
      SETTINGS = {
        "asteroidshipmining" => "asteroid",
        "surfaceshipmining" => "surface"
      }.freeze

      ELEMENT_PROPERTIES = {
        instability: "elementInstability",
        resistance: "elementResistance",
        optimal_window_midpoint: "elementOptimalWindowMidpoint",
        optimal_window_randomness: "elementOptimalWindowMidpointRandomness",
        optimal_window_thinness: "elementOptimalWindowThinness",
        explosion_multiplier: "elementExplosionMultiplier",
        cluster_factor: "elementClusterFactor"
      }.freeze

      def all
        parsed_deposits = deposits
        parsed_ores = ores(parsed_deposits)

        if parsed_deposits.blank?
          clear_once("#{export_path}/#{ORES_FOLDER}")
          clear_once("#{export_path}/#{DEPOSITS_FOLDER}")
          return
        end

        save_items(parsed_ores, folder: ORES_FOLDER)
        save_items(parsed_deposits, folder: DEPOSITS_FOLDER)
      end

      # Only the ores a spawned rock contains: the rest are test elements or
      # ores the build has no rock for yet.
      def ores(parsed_deposits = deposits)
        used = parsed_deposits.flat_map { |deposit| deposit[:parts].pluck(:ore_key) }.to_set

        elements.values.select { |ore| used.include?(ore[:key]) }
      end

      def deposits
        compositions.filter_map do |ref, composition|
          category = composition_categories[ref]
          spawns = composition_spawns[ref]

          next if category.blank? || spawns.blank?

          parts = composition_parts(composition[:values])

          next if parts.blank?

          setting = SETTINGS[File.basename(File.dirname(composition[:values]["__path"].to_s))]

          {
            key: composition[:key].downcase,
            sc_ref: ref,
            name: deposit_name(composition[:values], parts),
            category:,
            setting:,
            minimum_distinct_elements: composition[:values]["minimumDistinctElements"]&.to_i,
            decay_per_mass: category_params[category]&.dig(:decay_per_mass),
            **rock_size(ref, parts, category, setting),
            parts:,
            spawns: spawns.sort_by { |spawn| [spawn[:provider_key], -spawn[:share]] }
          }
        end
      end

      # Ship rocks are named after their main ore, and a rock the text gives no
      # name falls back to the same.
      private def deposit_name(values, parts)
        localize_name(values["depositName"]) ||
          elements.values.find { |ore| ore[:key] == parts.first[:ore_key] }&.dig(:name)
      end

      # The smallest and largest rock of a type, as SCU and mass. A rock spawns
      # as one of its entity's shapes at a scale its preset draws, and the
      # records do not say which shape, so the range spans all of them:
      #
      #   volume = shape volume x (scale x shape multiplier)^3
      #   SCU    = volume x cSCUPerVolume / 100
      #   mass   = volume x the density of its mix
      #
      # Checked against eight scanned ship rocks, each within 0.1 %.
      # Always every key, nil where the export cannot size the rock, so a reload
      # of the same build clears a size it no longer has.
      private def rock_size(ref, parts, category, setting)
        unsized = {scu_min: nil, scu_max: nil, mass_min: nil, mass_max: nil}
        sizes = []

        Array.wrap(mineables_export[ref]).each do |mineable|
          next unless CATEGORIES[mineable["globalParams"]] == category

          presets = Array.wrap(mineable["presets"]).select { |preset| spawned_harvestables.include?(preset["ref"]) }
          shapes = Array.wrap(mineable["geometries"]).select do |shape|
            spawned_shape?(shape["tag"], setting) && shape["volume"].to_f >= MIN_VOLUME
          end

          presets.product(shapes).each do |preset, shape|
            multiplier = (shape["scaleMultiplier"] || 1).to_f

            %w[minScale maxScale].each do |scale|
              sizes << shape["volume"].to_f * (preset[scale].to_f * multiplier)**3
            end
          end
        end

        scu_per_volume = category_params[category]&.dig(:scu_per_volume)
        density = mix_density(parts)

        return unsized if sizes.blank? || scu_per_volume.blank? || density.blank?

        {
          scu_min: (sizes.min * scu_per_volume / 100).round(4),
          scu_max: (sizes.max * scu_per_volume / 100).round(4),
          mass_min: (sizes.min * density.min).round(4),
          mass_max: (sizes.max * density.max).round(4)
        }
      end

      private def spawned_shape?(tag, setting)
        tag.nil? || (setting == "asteroid" && ASTEROID_TAG.match?(tag.to_s))
      end

      # The lightest and heaviest mix a rock of this type can have. Each ore
      # lands somewhere in its range and the rest is inert, so an ore heavier
      # than inert adds the most at its maximum and the least at its minimum.
      private def mix_density(parts)
        by_ore = parts.group_by { |part| part[:ore_key] }
        densities = by_ore.keys.to_h { |key| [key, elements.values.find { |ore| ore[:key] == key }&.dig(:density)] }

        return if densities.values.any?(&:nil?)

        shares = by_ore.map do |key, slices|
          weight = densities[key] - INERT_DENSITY
          [slices.sum { |slice| slice[:min_percentage] }, slices.sum { |slice| slice[:max_percentage] }]
            .map { |percentage| weight * percentage / 100 }
            .minmax
        end

        [INERT_DENSITY + shares.sum(&:first), INERT_DENSITY + shares.sum(&:last)]
      end

      private def mineables_export
        @mineables_export ||= begin
          file = "#{base_path}/#{MINEABLES_FILE}"
          mineables = File.exist?(file) ? JSON.parse(File.read(file))["mineables"] : nil

          Array.wrap(mineables).group_by { |mineable| mineable["composition"] }
        end
      end

      # Every harvestable a mining group of some provider lists. The export
      # names presets the providers never use -- the per-type asteroids -- whose
      # scales would stretch a range to rocks that do not spawn.
      private def spawned_harvestables
        @spawned_harvestables ||= load_data(PROVIDERS_PATH).each_with_object(Set.new) do |item, refs|
          provider_groups(item[:values]).each do |group|
            group_elements(group).each { |element| refs << value_or_nil(element["harvestable"]) }
          end
        end
      end

      # Category to the figures its global params give every rock it covers.
      private def category_params
        @category_params ||= global_params_records.each_with_object({}) do |(key, values), index|
          category = CATEGORIES[key]

          next if category.blank?

          index[category] = {
            scu_per_volume: values["cSCUPerVolume"]&.to_f,
            decay_per_mass: values["decayPerMass"]&.to_f
          }
        end
      end

      private def composition_parts(values)
        Array.wrap(values.dig("compositionArray", "MineableCompositionPart")).filter_map do |part|
          ore = elements[value_or_nil(part["mineableElement"])]

          next if ore.blank?

          {
            ore_key: ore[:key],
            min_percentage: part["minPercentage"].to_f,
            max_percentage: part["maxPercentage"].to_f,
            probability: part["probability"].to_f,
            quality_scale: part["qualityScale"].to_f
          }
        end
      end

      private def elements
        @elements ||= load_data(ELEMENTS_PATH).each_with_object({}) do |item, index|
          ref = value_or_nil(item[:values]["__ref"])
          commodity = ore_commodities[value_or_nil(item[:values]["resourceType"])]

          next if ref.blank? || commodity.blank?

          name = localize_name(commodity)

          next if name.blank?

          index[ref] = {
            key: item[:key].downcase,
            sc_ref: ref,
            name:,
            commodity_sc_key: commodity,
            density: ore_densities[value_or_nil(item[:values]["resourceType"])],
            **ELEMENT_PROPERTIES.transform_values { |property| item[:values][property]&.to_f }
          }
        end
      end

      # Resource ref to the commodity key it is sold as.
      private def ore_commodities
        @ore_commodities ||= resource_database.each_with_object({}) do |values, index|
          next unless values["__type"] == RESOURCE_TYPE

          ref = value_or_nil(values["__ref"])
          key = commodity_key(values["displayName"])

          index[ref] = key if ref.present? && key.present?
        end
      end

      # Resource ref to its density in g/cm3, which is tonnes per cubic metre.
      private def ore_densities
        @ore_densities ||= resource_database.each_with_object({}) do |values, index|
          density = values.dig("densityType", "ResourceTypeDensity", "densityUnit", "GramsPerCubicCentimeter", "gramsPerCubicCentimeter")
          ref = value_or_nil(values["__ref"])

          index[ref] = density.to_f if ref.present? && density.present?
        end
      end

      private def compositions
        @compositions ||= load_data(COMPOSITIONS_PATH).each_with_object({}) do |item, index|
          ref = value_or_nil(item[:values]["__ref"])

          index[ref] = item if ref.present?
        end
      end

      # Composition ref to the category of the entities that spawn it.
      private def composition_categories
        @composition_categories ||= mineable_entities.values.each_with_object({}) do |entity, index|
          index[entity[:composition]] ||= entity[:category]
        end
      end

      private def mineable_entities
        @mineable_entities ||= load_data(ENTITIES_PATH).each_with_object({}) do |item, index|
          ref = value_or_nil(item[:values]["__ref"])
          params = item[:values].dig("Components", "MineableParams")

          next if ref.blank? || !params.is_a?(Hash)

          category = CATEGORIES[global_params[value_or_nil(params["globalParams"])]]
          composition = value_or_nil(params["composition"])

          next if category.blank? || composition.blank?

          index[ref] = {category:, composition:}
        end
      end

      # Global params ref to its record key, e.g. "MiningGlobalParamsShip".
      private def global_params
        @global_params ||= global_params_records.to_h { |key, values| [value_or_nil(values["__ref"]), key] }
      end

      # Record key to the global params record's attributes.
      private def global_params_records
        @global_params_records ||= Dir.glob("#{import_path}/mining/*.xml").each_with_object({}) do |file, index|
          data = Hash.from_xml(File.read(file))
          values = data.values.first

          next unless values.is_a?(Hash) && values["__type"] == "MiningGlobalParams"

          index[data.keys.first.split(".").last] = values
        end
      end

      # Harvestable ref to the composition its entity spawns.
      private def harvestable_compositions
        @harvestable_compositions ||= load_data(HARVESTABLES_PATH).each_with_object({}) do |item, index|
          entity = mineable_entities[value_or_nil(item[:values]["entityClass"])]

          index[value_or_nil(item[:values]["__ref"])] = entity[:composition] if entity.present?
        end
      end

      # Composition ref to every place it spawns, with its share of the mining
      # group it is listed in there. The share is the composition's weight over
      # the weights of everything in that group, so it reads the way the game
      # picks between them.
      private def composition_spawns
        @composition_spawns ||= load_data(PROVIDERS_PATH).each_with_object(Hash.new { |hash, key| hash[key] = [] }) do |item, index|
          provider_key = item[:key].downcase
          location_sc_key = provider_key.delete_prefix(PROVIDER_PREFIX)

          provider_groups(item[:values]).each do |group|
            weights = Hash.new(0.0)

            group_elements(group).each do |element|
              weights[harvestable_compositions[value_or_nil(element["harvestable"])]] += element["relativeProbability"].to_f
            end

            total = weights.values.sum

            next unless total.positive?

            weights.each do |composition, weight|
              next if composition.blank?

              index[composition] << {
                provider_key:,
                location_sc_key:,
                # Asteroid fields have presets but no starmap object of their
                # own, so this is the only name some of them get.
                name: localize(location_sc_key),
                share: (weight / total).round(4)
              }
            end
          end
        end
      end

      private def provider_groups(values)
        Array.wrap(values.dig("harvestableGroups", "HarvestableElementGroup"))
          .select { |group| group.is_a?(Hash) && MINING_GROUPS.include?(group["groupName"]) }
      end

      private def group_elements(group)
        Array.wrap(group.dig("harvestables", "HarvestableElement")).select { |element| element.is_a?(Hash) }
      end
    end
  end
end
