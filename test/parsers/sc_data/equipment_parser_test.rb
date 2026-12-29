# frozen_string_literal: true

require "test_helper"
require "tmpdir"

# `parse_equipment` returns early on a blank name, so a key the export declares
# in a spelling `translate` cannot match does not load nameless -- it does not
# load at all. 84 records were missing from the catalogue for that reason.
module ScData
  module Parser
    class EquipmentParserTest < ActiveSupport::TestCase
      SOURCE_PATH = "entities/scitem/characters/human/clothing"

      setup do
        @base_folder = Dir.mktmpdir
        @raw_path = "#{@base_folder}/raw/1.0.0"

        FileUtils.mkdir_p("#{@raw_path}/Data/Localization/english")
        File.write("#{@raw_path}/Data/Localization/english/global.ini", "")

        write_equipment("hdh_boots_01_01_13", name: "@item_Name_hdh_boots_01_01_13")

        @parser = ::ScData::Parser::EquipmentParser.new(
          base_folder: @base_folder, sc_version: "1.0.0", sc_environment: "test"
        )
      end

      teardown do
        FileUtils.remove_entry(@base_folder)
      end

      test "loads a record whose name the export declares with a plural marker" do
        @parser.translations = {"item_Name_hdh_boots_01_01_13,P" => "Novian \"Nighthunter\" Boots"}

        assert_equal "Novian \"Nighthunter\" Boots", parsed.fetch("hdh_boots_01_01_13")["name"]
      end

      test "loads a record whose name the export declares in another case" do
        @parser.translations = {"item_name_hdh_boots_01_01_13" => "P4-AR \"Star Kitten\" Rifle"}

        assert_equal "P4-AR \"Star Kitten\" Rifle", parsed.fetch("hdh_boots_01_01_13")["name"]
      end

      test "leaves out a suit's built-in part even when the export names it" do
        write_equipment("cds_combat_superheavy_arms_02_01_01", name: "@item_arms", type: "AttachedPart", sub_type: "Heavy")
        @parser.translations = {"item_arms" => "BUL-H4 Armor Arms Stronghold"}

        assert_not parsed.key?("cds_combat_superheavy_arms_02_01_01")
      end

      test "leaves out a record the export has not named at all" do
        @parser.translations = {}

        assert_empty parsed
      end

      # 25 of the records the index unlocks are named "PH - hdh_boots_01_01_13"
      # or "PLACEHOLDER - SPV Jacket". They are better left where they are.
      test "leaves out a record whose name the export marks as a placeholder" do
        @parser.translations = {"item_Name_hdh_boots_01_01_13,P" => "PH - hdh_boots_01_01_13"}

        assert_empty parsed
      end

      # A tint is a colourway a player can own, with a name of its own, so it is
      # listed as a version of its base rather than hidden.
      test "keeps a tint visible as a version of its base" do
        write_equipment("mrai_flightsuit_01_07", name: "@item_Name_mrai_flightsuit_01_07")
        write_equipment("mrai_flightsuit_01_07_tint02", name: "@item_Name_mrai_flightsuit_01_07_tint02")

        @parser.translations = {
          "item_Name_hdh_boots_01_01_13,P" => "Novian \"Nighthunter\" Boots",
          "item_Name_mrai_flightsuit_01_07" => "Neutrino Racing Flight Suit",
          "item_Name_mrai_flightsuit_01_07_tint02,P" => "Neutrino Racing Flight Suit WhiteHot"
        }

        assert_not parsed.fetch("mrai_flightsuit_01_07_tint02")["hidden"]
        assert_equal %w[mrai_flightsuit_01_07 mrai_flightsuit_01_07],
          parsed.values_at("mrai_flightsuit_01_07", "mrai_flightsuit_01_07_tint02").pluck("family_key")
      end

      test "files a weapon skin under its base weapon but not the weapon's magazine" do
        write_weapon("klwe_rifle_energy_01", "Gallant Rifle")
        write_weapon("klwe_rifle_energy_01_white02", "Gallant \"Boneyard\" Rifle")
        write_weapon("klwe_rifle_energy_01_white02_tow", "Gallant \"Boneyard\" Rifle")
        write_attachment("klwe_rifle_energy_01_mag", "Gallant Rifle Battery", sub_type: "Magazine")

        assert_equal ["klwe_rifle_energy_01"] * 3,
          parsed.values_at("klwe_rifle_energy_01", "klwe_rifle_energy_01_white02", "klwe_rifle_energy_01_white02_tow")
            .pluck("family_key")
        assert_nil parsed.fetch("klwe_rifle_energy_01_mag")["family_key"]
      end

      # Attachment keys extend other products': the Quell Suppressor is filed
      # under the Tacit's key, and a non-breaking space must not split a skin
      # from its base.
      test "files a version by its name as well as its key" do
        write_attachment("arma_barrel_supp_s1", "Tacit Suppressor1", sub_type: "Barrel")
        write_attachment("arma_barrel_supp_s1_02", "Quell Suppressor1", sub_type: "Barrel")
        write_weapon("behr_smg_ballistic_01", "P8-SC SMG")
        write_weapon("behr_smg_ballistic_01_black01", "P8-SC\u00A0\"Midnight\" SMG")
        write_attachment("lglt_flashlight_01_orange", "Tracer Laser Pointer Orange", sub_type: "BottomAttachment")
        write_attachment("lglt_flashlight_01_orange_green", "Tracer Laser Pointer Green", sub_type: "BottomAttachment")

        assert_nil parsed.fetch("arma_barrel_supp_s1_02")["family_key"]
        assert_equal "behr_smg_ballistic_01", parsed.fetch("behr_smg_ballistic_01_black01")["family_key"]
        assert_equal "lglt_flashlight_01_orange", parsed.fetch("lglt_flashlight_01_orange_green")["family_key"]
      end

      # The matte blue names only the blue it extends, not the red the family is
      # named after, and must not pull the blue out of that family.
      test "files a version of a version under the root" do
        write_weapon("wowb_pistol_toy_01", "WowBlast Pistol Red")
        write_weapon("wowb_pistol_toy_01_blue", "WowBlast Pistol Blue")
        write_weapon("wowb_pistol_toy_01_blue_matte", "WowBlast Pistol Blue Matte")

        assert_equal ["wowb_pistol_toy_01"] * 3,
          parsed.values_at("wowb_pistol_toy_01", "wowb_pistol_toy_01_blue", "wowb_pistol_toy_01_blue_matte")
            .pluck("family_key")
      end

      test "reads a possessive apostrophe as part of the name" do
        write_weapon("behr_rifle_ballistic_01", "Hunter's Rifle")
        write_weapon("behr_rifle_ballistic_01_tan01", "Hunter's 'Dune' Rifle")

        assert_equal "behr_rifle_ballistic_01", parsed.fetch("behr_rifle_ballistic_01_tan01")["family_key"]
      end

      test "keeps worn pieces of different kinds under one prefix apart" do
        write_equipment("invisible_medium_arms", name: "@item_Name_invisible_medium_arms",
          path: "entities/scitem/characters/human/armor", type: "Char_Armor_Arms")
        write_equipment("invisible_medium_legs", name: "@item_Name_invisible_medium_legs",
          path: "entities/scitem/characters/human/armor", type: "Char_Armor_Legs")
        @parser.translations = {
          "item_Name_hdh_boots_01_01_13" => "Novian Boots",
          "item_Name_invisible_medium_arms" => "GCD-Army Arms",
          "item_Name_invisible_medium_legs" => "GCD-Army Legs"
        }

        assert_equal [nil, nil], parsed.values_at("invisible_medium_arms", "invisible_medium_legs").pluck("family_key")
      end

      # Worn colourways have no base record to extend, so they share the key
      # without its colour instead.
      test "files worn colourways under their shared key" do
        write_equipment("hdh_boots_01_01_14", name: "@item_Name_hdh_boots_01_01_14")
        write_equipment("hdh_hat_01_01_01", name: "@item_Name_hdh_hat_01_01_01", type: "Char_Clothing_Hat")

        @parser.translations = {
          "item_Name_hdh_boots_01_01_13" => "Novian Boots Black",
          "item_Name_hdh_boots_01_01_14" => "Novian Boots Red",
          "item_Name_hdh_hat_01_01_01" => "Novian Hat"
        }

        assert_equal %w[hdh_boots_01_01 hdh_boots_01_01],
          parsed.values_at("hdh_boots_01_01_13", "hdh_boots_01_01_14").pluck("family_key")
        assert_nil parsed.fetch("hdh_hat_01_01_01")["family_key"]
      end

      test "reads a weapon's attachment ports and what it ships with" do
        write_weapon("klwe_rifle_energy_01", "Gallant Rifle", components_extra: <<~XML)
          <SEntityComponentDefaultLoadoutParams>
            <loadout>
              <SItemPortLoadoutManualParams>
                <entries>
                  <SItemPortLoadoutEntryParams itemPortName="magazine_attach" entityClassName="klwe_rifle_energy_01_mag" />
                  <SItemPortLoadoutEntryParams itemPortName="optics_attach" />
                </entries>
              </SItemPortLoadoutManualParams>
            </loadout>
          </SEntityComponentDefaultLoadoutParams>
          <SItemPortContainerComponentParams>
            <Ports>
              #{port("magazine_attach", "Magazine", min: 1, max: 1, required: "klwe_rifle_energy_01", provided: "klwe_rifle_energy_01")}
              #{port("optics_attach", "IronSight", min: 1, max: 2)}
              <SItemPortDef Name="item_grab" MinSize="0" MaxSize="0">
                <Types><SItemPortDefTypes Type="Misc" /></Types>
              </SItemPortDef>
            </Ports>
          </SItemPortContainerComponentParams>
        XML

        assert_equal [
          {
            "name" => "magazine_attach", "sub_types" => ["Magazine"], "min_size" => 1, "max_size" => 1,
            "required_tags" => ["klwe_rifle_energy_01"], "port_tags" => ["klwe_rifle_energy_01"],
            "default" => "klwe_rifle_energy_01_mag"
          },
          {"name" => "optics_attach", "sub_types" => ["IronSight"], "min_size" => 1, "max_size" => 2}
        ], parsed.fetch("klwe_rifle_energy_01")["ports"]
      end

      # Armour carries WeaponAttachment ports for its magazine pouches.
      test "reads what an undersuit offers armour and weapons, and what a piece needs to fit" do
        write_equipment("vgl_flightsuit_01_01_01", name: "Flight Suit", path: "entities/scitem/characters/human/armor/pu_armor/undersuit",
          type: "Char_Armor_Undersuit", components_extra: <<~XML)
            <SItemPortContainerComponentParams>
              <Ports>
                <SItemPortDef Name="Armor_Torso" MinSize="0" MaxSize="0" PortTags="nvy_flightsuit_01_01_01" RequiredPortTags="$nvy_flightsuit_01_01_01">
                  <Types><SItemPortDefTypes Type="Char_Armor_Torso" /></Types>
                </SItemPortDef>
                <SItemPortDef Name="wep_stocked_3" MinSize="2" MaxSize="5">
                  <Types>
                    <SItemPortDefTypes Type="WeaponPersonal">
                      <SubTypes><Enum value="Medium" /><Enum value="Large" /></SubTypes>
                    </SItemPortDefTypes>
                    <SItemPortDefTypes Type="FPS_Deployable" />
                  </Types>
                </SItemPortDef>
                <SItemPortDef Name="universal_necksock_undersuit" MinSize="0" MaxSize="0">
                  <Types><SItemPortDefTypes Type="Char_Accessory_Head" /></Types>
                </SItemPortDef>
              </Ports>
            </SItemPortContainerComponentParams>
          XML
        @parser.translations = {"Flight Suit" => "Flight Suit"}

        fit = parsed.fetch("vgl_flightsuit_01_01_01")["fit"]

        assert_equal "Char_Armor_Undersuit", fit["type"]
        assert_equal [
          {"name" => "Armor_Torso", "types" => [{"type" => "Char_Armor_Torso"}], "min_size" => 0, "max_size" => 0,
           "port_tags" => ["nvy_flightsuit_01_01_01"], "required_tags" => ["$nvy_flightsuit_01_01_01"]},
          {"name" => "wep_stocked_3", "types" => [{"type" => "WeaponPersonal", "sub_types" => %w[Medium Large]}],
           "min_size" => 2, "max_size" => 5}
        ], fit["ports"]
      end

      test "reads the gear ports a core offers, with the bone and helper each hangs by" do
        write_equipment("cds_core_01_01_01", name: "Core", path: "entities/scitem/characters/human/armor/pu_armor/heavy/core",
          type: "Char_Armor_Torso", components_extra: <<~XML)
            <SItemPortContainerComponentParams>
              <Ports>
                <SItemPortDef Name="magazine_attach_1" MinSize="1" MaxSize="1">
                  <Types>
                    <SItemPortDefTypes Type="WeaponAttachment"><SubTypes><Enum value="Magazine" /></SubTypes></SItemPortDefTypes>
                  </Types>
                  <AttachmentImplementation>
                    <SItemPortDefAttachmentImplementationBone>
                      <Helper><Helper Name="magazine_attach_1_override" ItemOffsetHelperName="attach_offset_left_01" /></Helper>
                    </SItemPortDefAttachmentImplementationBone>
                  </AttachmentImplementation>
                </SItemPortDef>
                <SItemPortDef Name="medPen_attach_1" MinSize="1" MaxSize="1">
                  <Types><SItemPortDefTypes Type="FPS_Consumable" /></Types>
                </SItemPortDef>
                <SItemPortDef Name="gadget_attach_1" MinSize="1" MaxSize="2">
                  <Types><SItemPortDefTypes Type="Gadget" /></Types>
                </SItemPortDef>
              </Ports>
            </SItemPortContainerComponentParams>
          XML
        @parser.translations = {"Core" => "Core"}

        assert_equal [
          {"name" => "magazine_attach_1", "types" => [{"type" => "WeaponAttachment", "sub_types" => ["Magazine"]}],
           "min_size" => 1, "max_size" => 1, "bone" => "magazine_attach_1_override", "item_helper" => "attach_offset_left_01"},
          {"name" => "medPen_attach_1", "types" => [{"type" => "FPS_Consumable"}], "min_size" => 1, "max_size" => 1},
          {"name" => "gadget_attach_1", "types" => [{"type" => "Gadget"}], "min_size" => 1, "max_size" => 2}
        ], parsed.fetch("cds_core_01_01_01")["fit"]["ports"]
      end

      test "reads what a worn piece holds from the container record, not its description" do
        ref = "54a89245-673d-4a56-8454-8488eb0d3fc8"
        container = "#{@raw_path}/Data/Libs/Foundry/Records/inventorycontainers/clothing/medium_legs.xml"
        FileUtils.mkdir_p(File.dirname(container))
        File.write(container, <<~XML)
          <InventoryContainer.medium_legs __type="InventoryContainer" __ref="#{ref}">
            <interiorDimensions x="0.2" y="0.27" z="0.2" />
            <inventoryType>
              <InventoryClosedContainerType>
                <capacity><SMicroCargoUnit microSCU="5500" /></capacity>
              </InventoryClosedContainerType>
            </inventoryType>
          </InventoryContainer.medium_legs>
        XML
        write_equipment("cds_legs_01_01_01", name: "Legs", path: "entities/scitem/characters/human/armor/pu_armor/medium/legs",
          type: "Char_Armor_Legs", components_extra: %(<SCItemInventoryContainerComponentParams containerParams="#{ref}" />))
        write_equipment("cds_legs_01_01_02", name: "Legs", path: "entities/scitem/characters/human/armor/pu_armor/medium/legs",
          type: "Char_Armor_Legs")
        @parser.translations = {"Legs" => "Legs"}

        assert_equal({"capacity" => 5500, "dimensions" => {"x" => 0.2, "y" => 0.27, "z" => 0.2}},
          parsed.fetch("cds_legs_01_01_01")["inventory"])
        assert_nil parsed.fetch("cds_legs_01_01_02")["inventory"]
      end

      test "reads what a pen and a magazine are, so a worn port can be asked about them" do
        write_equipment("crlf_consumable_healing_01", name: "Pen", path: "entities/scitem/consumables",
          type: "FPS_Consumable", sub_type: "MedPack")
        write_attachment("behr_rifle_ballistic_01_mag", "Magazine", sub_type: "Magazine")
        @parser.translations = @parser.translations.merge("Pen" => "Pen")

        assert_equal "FPS_Consumable", parsed.fetch("crlf_consumable_healing_01")["fit"]["type"]
        assert_equal "WeaponAttachment", parsed.fetch("behr_rifle_ballistic_01_mag")["fit"]["type"]
      end

      test "reads the tags a backpack demands of the port it goes on" do
        write_equipment("cds_combat_superheavy_backpack_01_01_01", name: "Backpack", path: "entities/scitem/characters/human/armor/pu_armor/heavy/backpack",
          type: "Char_Armor_Backpack", required_tags: "CdsSuperheavyBackpack_01")
        @parser.translations = {"Backpack" => "Backpack"}

        fit = parsed.fetch("cds_combat_superheavy_backpack_01_01_01")["fit"]

        assert_equal ["CdsSuperheavyBackpack_01"], fit["required_tags"]
        assert_nil fit["ports"]
      end

      test "reads no attachment ports off armour" do
        write_equipment("ccc_medium_armor_core_01_01_01", name: "@item_Name_ccc_medium_armor_core_01_01_01",
          path: "entities/scitem/characters/human/armor", type: "Char_Armor_Torso", components_extra: <<~XML)
            <SItemPortContainerComponentParams>
              <Ports>#{port("magazine_attach_1", "Magazine", min: 1, max: 1)}</Ports>
            </SItemPortContainerComponentParams>
          XML
        @parser.translations = {
          "item_Name_hdh_boots_01_01_13" => "Novian Boots",
          "item_Name_ccc_medium_armor_core_01_01_01" => "Citadel Core"
        }

        assert_nil parsed.fetch("ccc_medium_armor_core_01_01_01")["ports"]
      end

      test "reads the tags an attachment requires of its port" do
        write_attachment("apar_hmg_ballistic_01_mag", "Animus Missile Launcher Magazine", sub_type: "Magazine",
          required_tags: "hmg_mag_port")

        assert_equal ["hmg_mag_port"], parsed.fetch("apar_hmg_ballistic_01_mag")["required_tags"]
      end

      test "reads glasses as eyewear" do
        write_equipment("r6p_glasses_01_01_01", name: "@item_Name_r6p_glasses_01_01_01",
          path: "entities/scitem/characters/human/head/npc/eyes/accessories", type: "Char_Accessory_Eyes")
        @parser.translations = {"item_Name_r6p_glasses_01_01_01" => "Yaeger Aviator Glasses"}

        assert_equal %w[clothing eyewear], parsed.fetch("r6p_glasses_01_01_01").values_at("equipment_type", "slot")
      end

      test "reads a garment past the outfit line or faction its key names first" do
        {
          "cba_chef_jacket_01_01_01" => "Char_Clothing_Torso_1",
          "spv_bioticorp_rep_heels_01_01_01" => "Char_Clothing_Feet",
          "sc_nvy_bdu_trouser_01_01_01" => "Char_Clothing_Legs",
          "mannequin_displaycore" => "Char_Armor_Torso"
        }.each do |key, type|
          write_equipment(key, name: "@item_Name_#{key}", type:)
        end
        @parser.translations = {
          "item_Name_cba_chef_jacket_01_01_01" => "Grammercy Food Service Jacket",
          "item_Name_spv_bioticorp_rep_heels_01_01_01" => "Dovo Shoes",
          "item_Name_sc_nvy_bdu_trouser_01_01_01" => "Combat Readiness Uniform Trousers",
          "item_Name_mannequin_displaycore" => "Display Core"
        }

        assert_equal "jacket", parsed.fetch("cba_chef_jacket_01_01_01")["item_type"]
        assert_equal "shoes", parsed.fetch("spv_bioticorp_rep_heels_01_01_01")["item_type"]
        assert_equal "pants", parsed.fetch("sc_nvy_bdu_trouser_01_01_01")["item_type"]
        assert_nil parsed.fetch("mannequin_displaycore")["item_type"]
      end

      test "reads a garment whose header rates it as armour as the garment" do
        write_equipment("thp_jacket_01_01_01", name: "@item_Name_thp_jacket_01_01_01",
          type: "Char_Clothing_Torso_1", description: "@item_Desc_thp_jacket_01_01_01")
        @parser.translations = {
          "item_Name_thp_jacket_01_01_01" => "Field Jacket",
          "item_Desc_thp_jacket_01_01_01" => "Item Type: Heavy Armor\\n\\nWarm."
        }

        assert_equal %w[clothing jacket], parsed.fetch("thp_jacket_01_01_01").values_at("equipment_type", "item_type")
      end

      test "reads undescribed armour by the weight its key names, as the described armour reads" do
        {
          "kap_combat_heavy_arms_02_03_01" => "Char_Armor_Arms",
          "kap_combat_heavy_backpack_01_01_10" => "Char_Armor_Backpack",
          "mrai_flightsuit_helmet_01_01_01" => "Char_Armor_Helmet",
          "mrai_flightsuit_light_arms_01_01_01" => "Char_Armor_Arms",
          "mrai_flightsuit_01_01_01" => "Char_Armor_Undersuit",
          "nvy_pilot_undersuit_01_01_01" => "Char_Armor_Undersuit"
        }.each do |key, type|
          write_equipment(key, name: "@item_Name_#{key}", path: "entities/scitem/characters/human/armor", type:)
        end
        @parser.translations = {
          "item_Name_kap_combat_heavy_arms_02_03_01" => "Monde Arms",
          "item_Name_kap_combat_heavy_backpack_01_01_10" => "Monde Backpack",
          "item_Name_mrai_flightsuit_helmet_01_01_01" => "Neutrino Racing Helmet",
          "item_Name_mrai_flightsuit_light_arms_01_01_01" => "Neutrino Racing Arms",
          "item_Name_mrai_flightsuit_01_01_01" => "Neutrino Racing Flight Suit",
          "item_Name_nvy_pilot_undersuit_01_01_01" => "OMNI-CFS-Diamond Flight Suit"
        }

        assert_equal "heavy_armor", parsed.fetch("kap_combat_heavy_arms_02_03_01")["item_type"]
        assert_equal "heavy_backpack", parsed.fetch("kap_combat_heavy_backpack_01_01_10")["item_type"]
        assert_equal "flight_helmet", parsed.fetch("mrai_flightsuit_helmet_01_01_01")["item_type"]
        assert_equal "light_armor", parsed.fetch("mrai_flightsuit_light_arms_01_01_01")["item_type"]
        assert_equal "flight_suit", parsed.fetch("mrai_flightsuit_01_01_01")["item_type"]
        assert_equal "undersuit", parsed.fetch("nvy_pilot_undersuit_01_01_01")["item_type"]
      end

      test "reads a weapon mount's class past the mount and a short grenade key as a grenade" do
        write_equipment("weaponmount_nvtc_optics_holo_x1_s1", name: "@item_Name_weaponmount_nvtc_optics_holo_x1_s1",
          path: "entities/scitem/weapons/weapon_modifier", type: "WeaponAttachment")
        write_equipment("ksar_gren_frag_01", name: "@item_Name_ksar_gren_frag_01",
          path: "entities/scitem/weapons/throwable", type: "Grenade")
        @parser.translations = {
          "item_Name_weaponmount_nvtc_optics_holo_x1_s1" => "Gamma (1x Holographic)",
          "item_Name_ksar_gren_frag_01" => "Scorch Plasma Grenade"
        }

        assert_equal "weapon_scope", parsed.fetch("weaponmount_nvtc_optics_holo_x1_s1")["item_type"]
        assert_equal "grenade", parsed.fetch("ksar_gren_frag_01")["item_type"]
      end

      test "files the hand-held gadgets the game calls weapons as tools" do
        write_equipment("grin_multitool_01", name: "@item_Name_grin_multitool_01",
          path: "entities/scitem/weapons/fps_weapons", type: "WeaponPersonal", sub_type: "Gadget")
        write_equipment("crlf_medgun_01", name: "@item_Name_crlf_medgun_01",
          path: "entities/scitem/weapons/fps_weapons", type: "WeaponPersonal", sub_type: "Small",
          description: "@item_Desc_crlf_medgun_01")
        write_equipment("crlf_medgun_02", name: "@item_Name_crlf_medgun_02",
          path: "entities/scitem/weapons/fps_weapons", type: "WeaponPersonal", sub_type: "Small")
        write_equipment("behr_ltp_kinetic_01", name: "@item_Name_behr_ltp_kinetic_01",
          path: "entities/scitem/weapons/fps_weapons", type: "WeaponPersonal", sub_type: "Small")
        @parser.translations = {
          "item_Name_grin_multitool_01" => "Pyro RYT Multi-Tool",
          "item_Name_crlf_medgun_01" => "ParaMed Medical Device",
          "item_Desc_crlf_medgun_01" => "Item Type: Medical Device\\n\\nHeals.",
          "item_Name_crlf_medgun_02" => "LifeGuard Medical Device",
          "item_Name_behr_ltp_kinetic_01" => "ADO-5 Laser Mine"
        }

        assert_equal %w[tool multitool], parsed.fetch("grin_multitool_01").values_at("equipment_type", "item_type")
        assert_equal %w[tool medical_device], parsed.fetch("crlf_medgun_01").values_at("equipment_type", "item_type")
        assert_equal %w[tool medical_tool], parsed.fetch("crlf_medgun_02").values_at("equipment_type", "item_type")
        assert_equal %w[weapon mine], parsed.fetch("behr_ltp_kinetic_01").values_at("equipment_type", "item_type")
      end

      test "reads the flares and tool cases among the props by their key" do
        write_equipment("carryable_1h_cu_glowstick_blue", name: "@item_Nameun_portable_light_1_a_cyan",
          path: "entities/scitem/flair/carryables", type: "WeaponPersonal", description: "@item_Desc_flare")
        write_equipment("carryable_2h_fl_container_anim_medgun_1_a", name: "@item_Name_medic_kit",
          path: "entities/scitem/carryables/2h", type: "Misc")
        @parser.translations = {
          "item_Nameun_portable_light_1_a_cyan" => "Cyan QuikFlarePro",
          "item_Desc_flare" => "Item Type: Grenade\\n\\nGlows longer than regular flares.",
          "item_Name_medic_kit" => "Field Medic Kit"
        }

        assert_equal %w[tool flare], parsed.fetch("carryable_1h_cu_glowstick_blue").values_at("equipment_type", "item_type")
        assert_equal %w[tool tool_case],
          parsed.fetch("carryable_2h_fl_container_anim_medgun_1_a").values_at("equipment_type", "item_type")
      end

      test "files the mining gadgets and the flair by their folder" do
        write_equipment("mining_gadget_thcn_boremax", name: "@item_Name_boremax",
          path: "entities/scitem/weapons/devices", type: "Gadget", description: "@item_Desc_boremax")
        write_equipment("flair_model_freelancer", name: "@item_Name_freelancer_model",
          path: "entities/scitem/flair/models", type: "Flair_Surface")
        @parser.translations = {
          "item_Name_boremax" => "BoreMax",
          "item_Desc_boremax" => "Manufacturer: Thermyte Concern\\nItem Type: Mining Gadget\\n\\nKeeps clusters together.",
          "item_Name_freelancer_model" => "Freelancer Model"
        }

        assert_equal %w[mining_gadget mining_gadget],
          parsed.fetch("mining_gadget_thcn_boremax").values_at("equipment_type", "item_type")
        assert_equal ["flair", nil], parsed.fetch("flair_model_freelancer").values_at("equipment_type", "item_type")
      end

      test "files a recalled cryptokey with the cryptokeys" do
        write_equipment("fps_consumable_cryptokey_01", name: "icePick Cryptokey (Recalled)",
          path: "entities/scitem/consumables", type: "Misc", sub_type: "Harvestable")

        assert_equal %w[hacking_tool cryptokey],
          parsed.fetch("fps_consumable_cryptokey_01").values_at("equipment_type", "item_type")
      end

      test "types each carryable by what it is" do
        write_carryable("food_burger_wham_01_a", "Whamburger", type: "Food", sub_type: "Junk")
        write_carryable("carryable_tbo_inventorycontainer_8scu", "Stor*All 8 SCU Self-Storage Container",
          type: "InventoryContainer", sub_type: "Cargo", folder: "tractorbeamonly",
          attach_extra: %(<inventoryOccupancyVolume><SStandardCargoUnit standardCargoUnits="8" /></inventoryOccupancyVolume>))
        write_carryable("carryable_1h_cy_flair_poster_ht", "Hull C Poster", sub_type: "Utility")
        write_carryable("bltr_consumable_hackingchip_01", "Tigersclaw", type: "FPS_Consumable", sub_type: "Hacking")
        write_carryable("ori_game_chess_1_king_a", "Origin White King", type: "Gadget")

        assert_equal "sustenance", parsed.fetch("food_burger_wham_01_a")["equipment_type"]
        assert_equal ["container", 8.0],
          parsed.fetch("carryable_tbo_inventorycontainer_8scu").values_at("equipment_type", "volume")
        assert_equal "flair", parsed.fetch("carryable_1h_cy_flair_poster_ht")["equipment_type"]
        assert_equal %w[hacking_tool cryptokey],
          parsed.fetch("bltr_consumable_hackingchip_01").values_at("equipment_type", "item_type")
        assert_equal ["carryable", nil], parsed.fetch("ori_game_chess_1_king_a").values_at("equipment_type", "item_type")
      end

      test "reads the mobiGlas casings and thruster packs from the suit folder, and nothing else there" do
        write_equipment("mobiglas_02", name: "@item_Name_mobiglas_02", path: "entities/scitem/suit", type: "MobiGlas")
        write_equipment("m_slaver_medium_jetpack", name: "@item_Name_fireshot",
          path: "entities/scitem/suit/thrusterpack/slaver", type: "Suit", sub_type: "ThrusterPack")
        write_equipment("rrs_radar_suit", name: "@item_Name_radar", path: "entities/scitem/suit", type: "Radar")
        @parser.translations = {
          "item_Name_hdh_boots_01_01_13" => "Novian \"Nighthunter\" Boots",
          "item_Name_mobiglas_02" => "mobiGlas Crimson Casing",
          "item_Name_fireshot" => "F1M-Fireshot",
          "item_Name_radar" => "Suit Radar"
        }

        assert_equal %w[clothing mobiglas_casing], parsed.fetch("mobiglas_02").values_at("equipment_type", "item_type")
        assert_equal %w[armor thruster_pack],
          parsed.fetch("m_slaver_medium_jetpack").values_at("equipment_type", "item_type")
        assert_not parsed.key?("rrs_radar_suit")
      end

      # Harvestables, SLAM and the commodity crates carry a commodity's name,
      # and the commodities parser loads them from the same records.
      test "leaves out the carryables that are cargo, commodities or mission props" do
        write_carryable("carryable_tbo_fl_16scu_commodity_processedgoods_shipammunition", "Ship Ammunition",
          type: "Cargo", sub_type: "Cargo", folder: "tractorbeamonly")
        write_carryable("harvestable_heart_of_the_woods", "Heart of the Woods", sub_type: "Harvestable",
          components_extra: %(<SCItemPurchasableParams displayName="@items_commodities_heartofthewoods" />))
        write_carryable("carryable_2h_fl_05x05x05_missionitem_pizzabox_1_a", "Pizza Box")
        write_carryable("carryable_1h_sq_datapad_fluff_fffinale", "Datapad")

        assert_equal ["hdh_boots_01_01_13"], parsed.keys
      end

      test "keeps a helmet the game names after another piece of the same armour" do
        {
          "qrt_specialist_heavy_core_01_01_12" => "Char_Armor_Torso",
          "qrt_specialist_heavy_helmet_01_01_12" => "Char_Armor_Helmet"
        }.each do |key, type|
          write_equipment(key, name: "@item_Name_#{key}", path: "entities/scitem/characters/human/armor", type:)
        end
        @parser.translations = {
          "item_Name_qrt_specialist_heavy_core_01_01_12" => "Antium Core Jet",
          "item_Name_qrt_specialist_heavy_helmet_01_01_12" => "Antium Core Jet"
        }

        assert_equal [false, false],
          parsed.values_at("qrt_specialist_heavy_core_01_01_12", "qrt_specialist_heavy_helmet_01_01_12").pluck("hidden")
      end

      test "names a piece the game names after another piece by that piece's colourway" do
        {
          "qrt_specialist_heavy_core_01_01_12" => "Char_Armor_Torso",
          "qrt_specialist_heavy_helmet_01_01_12" => "Char_Armor_Helmet",
          "qrt_specialist_heavy_helmet_01_01_13" => "Char_Armor_Helmet",
          "qrt_specialist_heavy_arms_01_01_12" => "Char_Armor_Arms",
          "qrt_specialist_heavy_arms_01_01_13" => "Char_Armor_Arms"
        }.each do |key, type|
          write_equipment(key, name: "@item_Name_#{key}", path: "entities/scitem/characters/human/armor", type:)
        end
        @parser.translations = {
          "item_Name_qrt_specialist_heavy_core_01_01_12" => "Antium Core Jet",
          "item_Name_qrt_specialist_heavy_helmet_01_01_12" => "Antium Core Jet",
          "item_Name_qrt_specialist_heavy_helmet_01_01_13" => "Antium Helmet Maroon",
          "item_Name_qrt_specialist_heavy_arms_01_01_12" => "Antium Arms Jet",
          "item_Name_qrt_specialist_heavy_arms_01_01_13" => "Antium Helmet Jet"
        }

        assert_equal ["Antium Core Jet", "Antium Helmet Jet", "Antium Helmet Maroon", "Antium Arms Jet", "Antium Arms Maroon"],
          parsed.values_at(
            "qrt_specialist_heavy_core_01_01_12", "qrt_specialist_heavy_helmet_01_01_12",
            "qrt_specialist_heavy_helmet_01_01_13", "qrt_specialist_heavy_arms_01_01_12",
            "qrt_specialist_heavy_arms_01_01_13"
          ).pluck("name")
      end

      test "swaps the slot word of a misnamed piece whose namesake is not in the build" do
        write_equipment("cds_armor_heavy_legs_02_04_xenothreat", name: "@item_Name_legs",
          path: "entities/scitem/characters/human/armor", type: "Char_Armor_Legs")
        @parser.translations = {"item_Name_legs" => "ADP-mk4 Core Justified"}

        assert_equal "ADP-mk4 Legs Justified", parsed.fetch("cds_armor_heavy_legs_02_04_xenothreat")["name"]
      end

      test "shows one of the same carried prop filed under two keys" do
        write_carryable("plushy_orison_whale_1_a", "Finley the Stormwal Plushie")
        write_carryable("carryable_1h_cy_toy_plushy_orison_whale_1_a", "Finley the Stormwal Plushie", sub_type: "Personal")

        assert_equal [false, true],
          parsed.values_at("carryable_1h_cy_toy_plushy_orison_whale_1_a", "plushy_orison_whale_1_a").pluck("hidden")
      end

      # The Venture Starwalker helmet in 4.10.3 opens its description with a
      # line break.
      test "hides the valakkar's spit, which borrows the BR-2's name" do
        write_weapon("behr_shotgun_ballistic_01", "BR-2 Shotgun")
        write_weapon("vlk_spewgun_ballistic_reference", "BR-2 Shotgun")
        write_attachment("vlk_spewgun_ballistic_01_mag", "BR-2 Shotgun Magazine (12 cap)", sub_type: "Magazine")

        assert_not parsed.fetch("behr_shotgun_ballistic_01")["hidden"]
        assert parsed.fetch("vlk_spewgun_ballistic_reference")["hidden"]
        assert parsed.fetch("vlk_spewgun_ballistic_01_mag")["hidden"]
      end

      test "reads a gun's fire modes off the round its magazine names" do
        ammo_folder = "#{@raw_path}/#{::ScData::Parser::BaseParser::FOUNDRY_PATH}/ammoparams/fps"
        FileUtils.mkdir_p(ammo_folder)
        File.write("#{ammo_folder}/behr_rifle_ballistic_01_ammo.xml", <<~XML)
          <AmmoParams.behr_rifle_ballistic_01_ammo __ref="00000000-0000-0000-0000-0000000a3300" speed="550" lifetime="2">
            <projectileParams>
              <BulletProjectileParams>
                <damage><DamageInfo DamagePhysical="12" DamageEnergy="0" /></damage>
              </BulletProjectileParams>
            </projectileParams>
          </AmmoParams.behr_rifle_ballistic_01_ammo>
        XML

        write_attachment("behr_rifle_ballistic_01_mag", "P4-AR Magazine", sub_type: "Magazine",
          ref: "00000000-0000-0000-0000-0000000a3301",
          components_extra: <<~XML)
            <SAmmoContainerComponentParams maxAmmoCount="40" maxRestockCount="3" ammoParamsRecord="00000000-0000-0000-0000-0000000a3300" />
          XML
        write_weapon("behr_rifle_ballistic_01", "P4-AR Rifle", components_extra: <<~XML)
          <SCItemWeaponComponentParams ammoContainerRecord="00000000-0000-0000-0000-0000000a3301">
            <fireActions>
              <SWeaponActionFireRapidParams name="Rapid" localisedName="@FireMode_Rapid" fireRate="810" heatPerShot="0">
                <launchParams>
                  <SProjectileLauncher ammoCost="1" pelletCount="1" damageMultiplier="1">
                    <spreadParams min="0.18" max="5" firstAttack="1.35" attack="1.25" decay="6.5" />
                  </SProjectileLauncher>
                </launchParams>
              </SWeaponActionFireRapidParams>
            </fireActions>
          </SCItemWeaponComponentParams>
        XML
        @parser.translations = @parser.translations.merge("FireMode_Rapid" => "[AUTO]")

        rifle = parsed.fetch("behr_rifle_ballistic_01")
        mode = rifle.dig("stats", "fire_modes", 0)

        assert_equal ["Auto", 12.0, 162.0], mode.values_at("label", "alpha", "dps")
        assert_equal [12.0, 162.0, "40.0"], rifle.values_at("alpha_damage", "dps", "storage")
        assert_equal({"size" => 40, "reserve" => 3}, parsed.fetch("behr_rifle_ballistic_01_mag").dig("stats", "magazine"))
      end

      test "reads the spec block of a description that opens with a blank line" do
        @parser.translations = {
          "item_Name_hdh_boots_01_01_13" => "Venture Helmet",
          "item_Desc_venture" => '\nItem Type: Light Armor \nDamage Reduction: 20% \n\nA helmet.'
        }
        write_equipment("hdh_boots_01_01_13", name: "@item_Name_hdh_boots_01_01_13", description: "@item_Desc_venture")

        record = parsed.fetch("hdh_boots_01_01_13")

        assert_equal "A helmet.", record["description"]
        assert_equal "20.0", record["damage_reduction"]
      end

      test "rates armor by its record where the description is out of date" do
        @parser.translations = {
          "item_Name_hdh_boots_01_01_13" => "ADP Legs",
          "item_Desc_adp" => 'Item Type: Heavy Armor\nTemp. Rating: -77 / 107 °C\nRadiation Protection: 52800 REM\nRadiation Scrub Rate: 251.1 REM/s\n\nLegs.'
        }
        write_equipment("hdh_boots_01_01_13", name: "@item_Name_hdh_boots_01_01_13", description: "@item_Desc_adp",
          components_extra: protection(-70, 100, 26_800, 145.8))

        record = parsed.fetch("hdh_boots_01_01_13")

        assert_equal "-70 / 100 °C", record["temperature_rating"]
        assert_equal "26800.0", record["radiation_protection"]
        assert_equal "145.8", record["radiation_scrub_rate"]
      end

      test "leaves a garment whose description states no rating unrated" do
        @parser.translations = {"item_Name_hdh_boots_01_01_13" => "Venture Boots"}
        write_equipment("hdh_boots_01_01_13", name: "@item_Name_hdh_boots_01_01_13",
          components_extra: protection(3, 34, 50, 5))

        record = parsed.fetch("hdh_boots_01_01_13")

        assert_nil record["temperature_rating"]
        assert_nil record["radiation_protection"]
      end

      test "rates armor by its resistance record where the description is out of date" do
        write_damage_resistance
        @parser.translations = {
          "item_Name_hdh_boots_01_01_13" => "Novikov Helmet",
          "item_Desc_novikov" => 'Item Type: Heavy Armor\nDamage Reduction: 25%\n\nA helmet.'
        }
        write_equipment("hdh_boots_01_01_13", name: "@item_Name_hdh_boots_01_01_13", description: "@item_Desc_novikov",
          components_extra: suit_armor)

        assert_equal "40.0", parsed.fetch("hdh_boots_01_01_13")["damage_reduction"]
      end

      test "leaves armor whose description states no damage reduction unrated" do
        write_damage_resistance
        @parser.translations = {"item_Name_hdh_boots_01_01_13" => "Venture Boots"}
        write_equipment("hdh_boots_01_01_13", name: "@item_Name_hdh_boots_01_01_13", components_extra: suit_armor)

        assert_nil parsed.fetch("hdh_boots_01_01_13")["damage_reduction"]
      end

      private def suit_armor
        %(<SCItemSuitArmorParams damageResistance="00000000-0000-0000-0000-00000000da3a" />)
      end

      private def write_damage_resistance
        folder = "#{@raw_path}/#{::ScData::Parser::BaseParser::FOUNDRY_PATH}/damage"

        FileUtils.mkdir_p(folder)
        File.write("#{folder}/heavyarmor.xml", <<~XML)
          <DamageResistanceMacro.HeavyArmor __ref="00000000-0000-0000-0000-00000000da3a">
            <damageResistance>
              <PhysicalResistance Multiplier="0.6" />
              <EnergyResistance Multiplier="0.6" />
            </damageResistance>
          </DamageResistanceMacro.HeavyArmor>
        XML
      end

      private def protection(min, max, capacity, dissipation)
        <<~XML
          <SCItemClothingParams>
            <TemperatureResistance MinResistance="#{min}" MaxResistance="#{max}" />
            <RadiationResistance MaximumRadiationCapacity="#{capacity}" RadiationDissipationRate="#{dissipation}" />
          </SCItemClothingParams>
        XML
      end

      # Memoized: a second `all` on the same parser writes over a folder
      # `clear_once` has already swept, which the parser reports as a duplicate.
      private def parsed
        @parsed ||= begin
          @parser.all

          Dir.glob("#{@base_folder}/parsed/test/equipment/*.json").to_h do |file|
            [File.basename(file, ".json"), JSON.parse(File.read(file))]
          end
        end
      end

      private def write_carryable(key, display_name, type: "Misc", sub_type: "UNDEFINED", folder: "1h", **)
        write_equipment(key, name: "@item_Name_#{key}", path: "entities/scitem/carryables/#{folder}", type:, sub_type:, **)
        name_record(key, display_name)
      end

      private def write_weapon(key, display_name, **)
        write_equipment(key, name: "@item_Name_#{key}", path: "entities/scitem/weapons/fps_weapons",
          type: "WeaponPersonal", sub_type: "Medium", **)
        name_record(key, display_name)
      end

      private def write_attachment(key, display_name, sub_type:, required_tags: nil, **)
        write_equipment(key, name: "@item_Name_#{key}", path: "entities/scitem/weapons/magazines",
          type: "WeaponAttachment", sub_type:, required_tags:, **)
        name_record(key, display_name)
      end

      private def name_record(key, display_name)
        @parser.translations = (@parser.translations || {}).merge(
          "item_Name_hdh_boots_01_01_13" => "Novian \"Nighthunter\" Boots",
          "item_Name_#{key}" => display_name
        )
      end

      private def port(name, sub_type, min:, max:, required: nil, provided: nil)
        tags = {"RequiredPortTags" => required, "PortTags" => provided}.compact.map { |attribute, value| %(#{attribute}="#{value}") }.join(" ")

        <<~XML
          <SItemPortDef Name="#{name}" MinSize="#{min}" MaxSize="#{max}" #{tags}>
            <Types>
              <SItemPortDefTypes Type="WeaponAttachment">
                <SubTypes><Enum value="#{sub_type}" /></SubTypes>
              </SItemPortDefTypes>
            </Types>
          </SItemPortDef>
        XML
      end

      private def write_equipment(key, name:, path: SOURCE_PATH, type: "Char_Clothing_Feet", sub_type: "UNDEFINED",
        description: "@LOC_EMPTY", attach_extra: "", components_extra: "", required_tags: nil,
        ref: "00000000-0000-0000-0000-00000000beef")
        folder = "#{@raw_path}/#{::ScData::Parser::BaseParser::FOUNDRY_PATH}/#{path}"

        FileUtils.mkdir_p(folder)

        File.write("#{folder}/#{key}.xml", <<~XML)
          <EntityClassDefinition.#{key} __ref="#{ref}">
            <Components>
              <SAttachableComponentParams>
                <AttachDef Type="#{type}" SubType="#{sub_type}" Size="1" Grade="1" Tags="#{key}"#{%( RequiredTags="#{required_tags}") if required_tags}>
                  <Localization Name="#{name}" ShortName="@LOC_EMPTY" Description="#{description}" />
                  #{attach_extra}
                </AttachDef>
              </SAttachableComponentParams>
              #{components_extra}
            </Components>
          </EntityClassDefinition.#{key}>
        XML
      end
    end
  end
end
