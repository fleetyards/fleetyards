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

        global_params("miningglobalparamsship", "MiningGlobalParamsShip", SHIP_PARAMS)
        global_params("miningglobalparamsfps", "MiningGlobalParamsFPS", FPS_PARAMS)
        global_params("miningglobalparamsfps_obstacle", "MiningGlobalParamsFPS_Obstacle", OBSTACLE_PARAMS)

        resource_types(
          %(<ResourceType.Gold_Ore displayName="@items_commodities_gold_ore" __type="ResourceType" __ref="#{GOLD_RESOURCE}" />),
          %(<ResourceType.Iron_Ore displayName="@items_commodities_iron_ore" __type="ResourceType" __ref="#{IRON_RESOURCE}" />)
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

      private def global_params(key, name, ref)
        write("mining/#{key}", "MiningGlobalParams", ref, "", element_name: name)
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
