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

          {
            key: composition[:key].downcase,
            sc_ref: ref,
            name: deposit_name(composition[:values], parts),
            category:,
            setting: SETTINGS[File.basename(File.dirname(composition[:values]["__path"].to_s))],
            minimum_distinct_elements: composition[:values]["minimumDistinctElements"]&.to_i,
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
        @global_params ||= Dir.glob("#{import_path}/mining/*.xml").each_with_object({}) do |file, index|
          data = Hash.from_xml(File.read(file))
          values = data.values.first

          next unless values.is_a?(Hash) && values["__type"] == "MiningGlobalParams"

          index[value_or_nil(values["__ref"])] = data.keys.first.split(".").last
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
