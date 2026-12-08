# frozen_string_literal: true

require "test_helper"
require "tmpdir"

module ScData
  module Parser
    class MiningParserTest < ActiveSupport::TestCase
      RECORDS_PATH = "Data/Libs/Foundry/Records"

      SHIP_PARAMS = "a0000000-0000-4000-8000-000000000001"
      FPS_PARAMS = "a0000000-0000-4000-8000-000000000002"
      OBSTACLE_PARAMS = "a0000000-0000-4000-8000-000000000003"

      GOLD_RESOURCE = "b0000000-0000-4000-8000-000000000001"
      IRON_RESOURCE = "b0000000-0000-4000-8000-000000000002"

      GOLD = "c0000000-0000-4000-8000-000000000001"
      IRON = "c0000000-0000-4000-8000-000000000002"
      UNSOLD = "c0000000-0000-4000-8000-000000000003"

      GOLD_ROCK = "d0000000-0000-4000-8000-000000000001"
      IRON_ROCK = "d0000000-0000-4000-8000-000000000002"
      UNSPAWNED_ROCK = "d0000000-0000-4000-8000-000000000003"
      CAVE_ROCK = "d0000000-0000-4000-8000-000000000004"

      setup do
        @base_folder = Dir.mktmpdir
        @raw_path = "#{@base_folder}/raw/1.0.0"

        FileUtils.mkdir_p("#{@raw_path}/Data/Localization/english")
        File.write("#{@raw_path}/Data/Localization/english/global.ini", <<~INI)
          items_commodities_gold_ore=Gold (Ore)
          items_commodities_iron_ore=Iron (Ore)
          hud_mining_rock_name_1=Shale Deposit
          Stanton1a=Arial
        INI

        global_params("miningglobalparamsship", "MiningGlobalParamsShip", SHIP_PARAMS,
          cSCUPerVolume: 0.7, decayPerMass: 0.2)
        global_params("miningglobalparamsfps", "MiningGlobalParamsFPS", FPS_PARAMS,
          cSCUPerVolume: 3, decayPerMass: 0.2)
        global_params("miningglobalparamsfps_obstacle", "MiningGlobalParamsFPS_Obstacle", OBSTACLE_PARAMS)

        resource_types(
          density_record("Gold_Ore", "items_commodities_gold_ore", GOLD_RESOURCE, 19.32),
          density_record("Iron_Ore", "items_commodities_iron_ore", IRON_RESOURCE, 7.874)
        )

        element("gold_ore", GOLD, GOLD_RESOURCE, resistance: 0.5, instability: 550)
        element("iron_ore", IRON, IRON_RESOURCE, resistance: 0.2, instability: 100)
        element("test_ore", UNSOLD, "b0000000-0000-4000-8000-0000000000ff", resistance: 0, instability: 0)

        @parser = ::ScData::Parser::MiningParser.new(
          base_folder: @base_folder, sc_version: "1.0.0", sc_environment: "test"
        )
      end

      teardown do
        FileUtils.remove_entry(@base_folder)
      end

      test "#deposits reads a spawned rock's ores, where it spawns and how it is mined" do
        rock("asteroidshipmining/commonshipmineablesasteroid_gold", GOLD_ROCK, "@items_commodities_gold_ore",
          parts: [[GOLD, 2, 6], [GOLD, 40, 84], [IRON, 5, 10]])
        spawning_entity("goldrock", GOLD_ROCK, SHIP_PARAMS)
        provider("system/stanton/hpp_stanton1a", "SpaceShip_Mineables" => {"goldrock" => 3, "ironrock" => 1})

        deposit = @parser.deposits.sole

        assert_equal "commonshipmineablesasteroid_gold", deposit[:key]
        assert_equal "Gold (Ore)", deposit[:name]
        assert_equal "ship", deposit[:category]
        assert_equal "asteroid", deposit[:setting]
        assert_equal [["gold_ore", 2.0, 6.0], ["gold_ore", 40.0, 84.0], ["iron_ore", 5.0, 10.0]],
          deposit[:parts].map { |part| part.values_at(:ore_key, :min_percentage, :max_percentage) }

        spawn = deposit[:spawns].sole

        assert_equal "stanton1a", spawn[:location_sc_key]
        assert_equal "Arial", spawn[:name]
        assert_in_delta 0.75, spawn[:share]
      end

      test "#deposits names a rock the text gives no name after its main ore" do
        rock("fps_gold", GOLD_ROCK, "@LOC_EMPTY", parts: [[GOLD, 50, 100]])
        spawning_entity("goldrock", GOLD_ROCK, FPS_PARAMS)
        provider("system/stanton/hpp_stanton1a", "FPS_Mineables" => {"goldrock" => 1})

        assert_equal "Gold (Ore)", @parser.deposits.sole[:name]
      end

      test "#deposits leaves out rocks nothing spawns and rocks that are not mined for ore" do
        rock("unspawned", UNSPAWNED_ROCK, "@hud_mining_rock_name_1", parts: [[GOLD, 50, 100]])
        rock("cave", CAVE_ROCK, "@hud_mining_rock_name_1", parts: [[IRON, 50, 100]])
        spawning_entity("caverock", CAVE_ROCK, OBSTACLE_PARAMS)
        provider("system/stanton/hpp_stanton1a", "FPS_Mineables" => {"caverock" => 1})

        assert_empty @parser.deposits
      end

      test "#deposits counts only the mining groups of a provider" do
        rock("fps_gold", GOLD_ROCK, "@hud_mining_rock_name_1", parts: [[GOLD, 50, 100]])
        spawning_entity("goldrock", GOLD_ROCK, FPS_PARAMS)
        provider("system/stanton/hpp_stanton1a", "Harvestables" => {"goldrock" => 1})

        assert_empty @parser.deposits
      end

      test "#ores reads the ores spawned rocks contain, named after the commodity they yield" do
        rock("shale_gold", GOLD_ROCK, "@hud_mining_rock_name_1", parts: [[GOLD, 50, 100], [UNSOLD, 0, 10]])
        spawning_entity("goldrock", GOLD_ROCK, FPS_PARAMS)
        provider("system/stanton/hpp_stanton1a", "FPS_Mineables" => {"goldrock" => 1})

        ore = @parser.ores.sole

        assert_equal "gold_ore", ore[:key]
        assert_equal GOLD, ore[:sc_ref]
        assert_equal "Gold (Ore)", ore[:name]
        assert_equal "items_commodities_gold_ore", ore[:commodity_sc_key]
        assert_in_delta 0.5, ore[:resistance]
        assert_in_delta 550, ore[:instability]
        assert_equal "hand", @parser.deposits.sole[:category]
      end

      # Gold weighs 19.32 and iron 7.874; inert counts as 1.
      #
      #   lightest mix: 1 + 18.32 x 0.50 + 6.874 x 0.05 = 10.5037
      #   heaviest mix: 1 + 18.32 x 0.90 + 6.874 x 0.10 = 18.1754
      test "#deposits sizes a rock from the shapes it spawns as and the presets that spawn it" do
        rock("asteroidshipmining/commonshipmineablesasteroid_gold", GOLD_ROCK, "@items_commodities_gold_ore",
          parts: [[GOLD, 50, 90], [IRON, 5, 10]])
        spawning_entity("goldrock", GOLD_ROCK, SHIP_PARAMS)
        provider("system/stanton/hpp_stanton1a", "SpaceShip_Mineables" => {"goldrock" => 1})
        mineables_export("MiningGlobalParamsShip", GOLD_ROCK, presets: [["goldrock", 0.5, 1], ["unused", 0.1, 3]])

        deposit = @parser.deposits.sole

        # 1000 x 0.5^3 = 125 up to the tagged 2000 x 1^3, at 0.7 cSCU a unit.
        assert_in_delta 0.875, deposit[:scu_min]
        assert_in_delta 14.0, deposit[:scu_max]
        assert_in_delta 125 * 10.5037, deposit[:mass_min], 0.01
        assert_in_delta 2000 * 18.1754, deposit[:mass_max], 0.01
        assert_in_delta 0.2, deposit[:decay_per_mass]
      end

      test "#deposits sizes a surface rock by its own shape alone" do
        rock("surfaceshipmining/commonshipmineables_gold", GOLD_ROCK, "@items_commodities_gold_ore",
          parts: [[GOLD, 50, 90], [IRON, 5, 10]])
        spawning_entity("goldrock", GOLD_ROCK, SHIP_PARAMS)
        provider("system/stanton/hpp_stanton1a", "SpaceShip_Mineables" => {"goldrock" => 1})
        mineables_export("MiningGlobalParamsShip", GOLD_ROCK, presets: [["goldrock", 0.5, 1]])

        assert_in_delta 7.0, @parser.deposits.sole[:scu_max]
      end

      test "#deposits leaves a rock unsized when the export has no file for it" do
        rock("fps_gold", GOLD_ROCK, "@items_commodities_gold_ore", parts: [[GOLD, 50, 100]])
        spawning_entity("goldrock", GOLD_ROCK, FPS_PARAMS)
        provider("system/stanton/hpp_stanton1a", "FPS_Mineables" => {"goldrock" => 1})

        deposit = @parser.deposits.sole

        assert_equal({scu_min: nil, scu_max: nil, mass_min: nil, mass_max: nil}, deposit.slice(:scu_min, :scu_max, :mass_min, :mass_max))
        assert_in_delta 0.2, deposit[:decay_per_mass]
      end

      test "#deposits sizes a rock only from the entities mined with its own tool" do
        rock("fps_gold", GOLD_ROCK, "@items_commodities_gold_ore", parts: [[GOLD, 50, 100]])
        spawning_entity("goldrock", GOLD_ROCK, FPS_PARAMS)
        provider("system/stanton/hpp_stanton1a", "FPS_Mineables" => {"goldrock" => 1})
        mineables_export("MiningGlobalParamsShip", GOLD_ROCK, presets: [["goldrock", 0.5, 1]])

        assert_nil @parser.deposits.sole[:scu_max]
      end

      test "#ores reads each ore's density" do
        rock("fps_gold", GOLD_ROCK, "@items_commodities_gold_ore", parts: [[GOLD, 50, 100]])
        spawning_entity("goldrock", GOLD_ROCK, FPS_PARAMS)
        provider("system/stanton/hpp_stanton1a", "FPS_Mineables" => {"goldrock" => 1})

        assert_in_delta 19.32, @parser.ores.sole[:density]
      end

      private def global_params(key, name, ref, **attributes)
        write("mining/#{key}", "MiningGlobalParams", ref, "", element_name: name, **attributes)
      end

      private def density_record(name, key, ref, density)
        unit = %(<GramsPerCubicCentimeter gramsPerCubicCentimeter="#{density}" />)

        density = "<densityType><ResourceTypeDensity><densityUnit>#{unit}</densityUnit></ResourceTypeDensity></densityType>"

        %(<ResourceType.#{name} displayName="@#{key}" __type="ResourceType" __ref="#{ref}">#{density}</ResourceType.#{name}>)
      end

      # One mineable entity of the rock, with its own untagged shape, a tagged
      # asteroid shape, the crystal it is stored as and a shape the exporter
      # read as next to nothing. `presets` are harvestable keys with their
      # scale; one no provider lists is a preset that never spawns it.
      private def mineables_export(params, composition, presets:)
        file = "#{@raw_path}/#{::ScData::Parser::MiningParser::MINEABLES_FILE}"
        FileUtils.mkdir_p(File.dirname(file))

        File.write(file, JSON.generate(
          mineables: [{
            entity: "rock",
            globalParams: params,
            composition:,
            geometries: [
              {tag: nil, volume: 1000, scaleMultiplier: 1},
              {tag: "Asteroid1", volume: 2000, scaleMultiplier: 1},
              {tag: "inventoryStoredEntity", volume: 5000, scaleMultiplier: 1},
              {tag: nil, volume: 0.001, scaleMultiplier: 1}
            ],
            presets: presets.map { |key, min, max| {ref: harvestable_ref(key), minScale: min, maxScale: max} }
          }]
        ))
      end

      private def element(key, ref, resource, resistance:, instability:)
        write("mining/mineableelements/#{key}", "MineableElement", ref, "",
          resourceType: resource, elementResistance: resistance, elementInstability: instability,
          elementOptimalWindowMidpoint: 0.5, elementOptimalWindowThinness: 2.1)
      end

      private def rock(path, ref, name, parts:)
        xml = parts.map do |element, min, max|
          %(<MineableCompositionPart mineableElement="#{element}" minPercentage="#{min}" maxPercentage="#{max}" probability="1" qualityScale="1" />)
        end

        write("mining/rockcompositionpresets/#{path}", "MineableComposition", ref,
          "<compositionArray>#{xml.join}</compositionArray>", depositName: name)
      end

      # A rock entity and the harvestable preset that spawns it, both keyed by
      # `key` so a provider can name the harvestable.
      private def spawning_entity(key, composition, params)
        write("entities/mineable/#{key}", "EntityClassDefinition", entity_ref(key),
          %(<Components><MineableParams globalParams="#{params}" composition="#{composition}" /></Components>))
        write("harvestable/harvestablepresets/#{key}", "HarvestablePreset", harvestable_ref(key), "",
          entityClass: entity_ref(key))
      end

      private def provider(path, groups)
        xml = groups.map do |group, weights|
          elements = weights.map do |key, weight|
            %(<HarvestableElement harvestable="#{harvestable_ref(key)}" relativeProbability="#{weight}" />)
          end

          %(<HarvestableElementGroup groupName="#{group}"><harvestables>#{elements.join}</harvestables></HarvestableElementGroup>)
        end

        write("harvestable/providerpresets/#{path}", "HarvestableProviderPreset", "e0000000-0000-4000-8000-000000000001",
          "<harvestableGroups>#{xml.join}</harvestableGroups>")
      end

      private def entity_ref(key)
        Digest::UUID.uuid_v5(Digest::UUID::OID_NAMESPACE, "entity:#{key}")
      end

      private def harvestable_ref(key)
        Digest::UUID.uuid_v5(Digest::UUID::OID_NAMESPACE, "harvestable:#{key}")
      end

      private def resource_types(*records)
        target = "#{@raw_path}/#{RECORDS_PATH}/#{::ScData::Parser::ResourceDatabase::RESOURCE_TYPES_PATH}"

        FileUtils.mkdir_p(File.dirname(target))

        File.write(target, "<Records>\n#{records.join}</Records>\n")
      end

      private def write(path, type, ref, body, element_name: File.basename(path), **attributes)
        file = "#{@raw_path}/#{RECORDS_PATH}/#{path}.xml"
        FileUtils.mkdir_p(File.dirname(file))

        element = "#{type}.#{element_name}"
        stated = attributes.compact.map { |name, value| %(#{name}="#{value}") }.join(" ")
        record_path = "libs/foundry/records/#{path}.xml"

        File.write(file, %(<#{element} #{stated} __type="#{type}" __ref="#{ref}" __path="#{record_path}">#{body}</#{element}>))
      end
    end
  end
end
