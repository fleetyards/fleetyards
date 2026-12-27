# frozen_string_literal: true

require "test_helper"
require "tmpdir"

# An item keeps its row whatever its name resolves to, so a key the export
# declares in a spelling `translate` cannot match loads the record nameless --
# 234 ship items, the Redeemer's and the Polaris' armour among them.
module ScData
  module Parser
    class ItemsParserTest < ActiveSupport::TestCase
      setup do
        @base_folder = Dir.mktmpdir
        @raw_path = "#{@base_folder}/raw/1.0.0"

        FileUtils.mkdir_p("#{@raw_path}/Data/Localization/english")
        File.write("#{@raw_path}/Data/Localization/english/global.ini", "")

        write_item(
          "armr_aegs_redeemer",
          name: "@item_NameARMR_AEGS_Redeemer",
          short_name: "@item_shortARMR_AEGS_Redeemer",
          description: "@item_DescARMR_AEGS_Redeemer"
        )

        @parser = ::ScData::Parser::ItemsParser.new(
          base_folder: @base_folder, sc_version: "1.0.0", sc_environment: "test"
        )
      end

      teardown do
        FileUtils.remove_entry(@base_folder)
      end

      test "carries a name the export declares with a plural marker" do
        @parser.translations = {"item_NameARMR_AEGS_Redeemer,P" => "Aegis Redeemer Ship Armor"}

        assert_equal "Aegis Redeemer Ship Armor", parsed["name"]
      end

      test "carries a name the export declares in another case" do
        @parser.translations = {"item_namearmr_aegs_redeemer" => "Aegis Redeemer Ship Armor"}

        assert_equal "Aegis Redeemer Ship Armor", parsed["name"]
      end

      test "carries a short name the export declares with a plural marker" do
        @parser.translations = {"item_shortARMR_AEGS_Redeemer,P" => "Redeemer Armor"}

        assert_equal "Redeemer Armor", parsed["short_name"]
      end

      test "keeps the row of an item the export has not named" do
        @parser.translations = {}

        assert_nil parsed["name"]
        assert_equal "armr_aegs_redeemer", parsed["key"]
      end

      # The description is left on `translate` on purpose: `describe` reads the
      # prose it returns, and the index would hand back the same paragraph with
      # its newlines already unescaped -- a different string for all 3019
      # descriptions the export writes with one.
      test "leaves the description as the export writes it" do
        @parser.translations = {
          "item_DescARMR_AEGS_Redeemer" => 'Item Type: Armor\nManufacturer: Aegis Dynamics'
        }

        assert_equal 'Item Type: Armor\nManufacturer: Aegis Dynamics', parsed["description"]
      end

      test "reads a module's medical beds by tier from the rooms the export places" do
        write_item("rsi_apollo_module_left_tier_2", name: "@item_NameModule", category: "module", type: "Module")
        FileUtils.mkdir_p("#{@raw_path}/derived")
        File.write("#{@raw_path}/derived/shiprooms.json", {
          items: {
            "RSI_Apollo_Module_Left_Tier_2" => [
              {medbedTiers: {"Clinic" => 2}, medbedRespawn: 2},
              {medbedTiers: {"Hospital" => 1}, medbedRespawn: 0}
            ]
          }
        }.to_json)

        assert_equal(
          {
            "tiers" => [{"tier" => 1, "name" => "Hospital", "beds" => 1}, {"tier" => 2, "name" => "Clinic", "beds" => 2}],
            "respawn_beds" => 2
          },
          parsed_item("rsi_apollo_module_left_tier_2")["medical_beds"]
        )
      end

      test "gives a module no medical beds where the export has no rooms file" do
        write_item("rsi_apollo_module_left_tier_2", name: "@item_NameModule", category: "module", type: "Module")

        assert_nil parsed_item("rsi_apollo_module_left_tier_2")["medical_beds"]
      end

      test "files a module named as a cosmetic part under body kits" do
        write_item("grey_shiv_cosmetic_front_a", name: "@item_NameMODU_GREY_Shiv_Cosmetic_Nose_SetA", category: "module", type: "Module")

        assert_equal "bodykit", parsed_item("grey_shiv_cosmetic_front_a")["category"]
      end

      test "keeps a module whose name is not a cosmetic part a module" do
        write_item("rsi_aurora_mk2_module_cargo", name: "@item_NameRSI_Aurora_Mk2_Module_Cargo", category: "module", type: "Module")

        assert_equal "module", parsed_item("rsi_aurora_mk2_module_cargo")["category"]
      end

      test "files a module kept with the cargo grids as a module" do
        write_item("misc_raptor_cargo_module", name: "@item_NameMISC_Raptor_Cargo_Module", category: "cargogrid", type: "Module")

        assert_equal "module", parsed_item("misc_raptor_cargo_module")["category"]
      end

      test "keeps a cargo grid a cargo grid" do
        write_item("misc_raptor_cargo_grid_main", name: "@item_NameCargoGrid", category: "cargogrid", type: "CargoGrid")

        assert_equal "cargogrid", parsed_item("misc_raptor_cargo_grid_main")["category"]
      end

      test "reads the box an item is held in on a cargo grid" do
        write_item("misl_s10", name: "@item_NameMissile", attach_extra: <<~XML)
          <inventoryOccupancyLocalBoundsMin x="-0.5" y="-5" z="-0.25" />
          <inventoryOccupancyLocalBoundsMax x="0.5" y="5" z="0.25" />
        XML

        assert_equal({"x" => 1.0, "y" => 10.0, "z" => 0.5}, parsed_item("misl_s10")["cargo_dimensions"])
      end

      test "names the frame an item stands in on a cargo grid" do
        write_item("misl_s01", name: "@item_NameMissile", static: <<~XML)
          <CargoGridOccupantProperties>
            <GeometryAddedWhenOnGrid path="Objects/prop/munitions_frame/Missile_Frame_S1_1_a.cgf" />
          </CargoGridOccupantProperties>
        XML

        assert_equal "missile_frame_s1_1_a", parsed_item("misl_s01")["cargo_frame"]
        assert_nil parsed_item("armr_aegs_redeemer")["cargo_frame"]
      end

      test "gives an item without a box no dimensions" do
        write_item("misl_s10", name: "@item_NameMissile", attach_extra: <<~XML)
          <inventoryOccupancyLocalBoundsMin x="0" y="0" z="0" />
          <inventoryOccupancyLocalBoundsMax x="0" y="0" z="0" />
        XML

        assert_nil parsed_item("misl_s10")["cargo_dimensions"]
      end

      private def parsed
        @parsed ||= begin
          @parser.all

          JSON.parse(File.read("#{@base_folder}/parsed/test/items/armr_aegs_redeemer.json"))
        end
      end

      # Any item in the tree, for a test that writes its own rather than reading
      # the one the setup always creates.
      private def parsed_item(key)
        @parser.all

        JSON.parse(File.read("#{@base_folder}/parsed/test/items/#{key}.json"))
      end

      # `normalize_tags` begins with `to_s`, so handing it the already-split
      # array turned the list into its own inspect output: every component in
      # the tree stored the single string `["$flightReady"]` rather than the tag
      # inside it. `required_tags` was always passed the raw value, which is why
      # only one of the pair was wrong.
      test "stores each tag on its own, rather than the array's inspect output" do
        write_item(
          "armr_tagged",
          name: "@item_NameTagged",
          tags: "$flightReady $drak_ironclad",
          required_tags: "$drak_ironclad"
        )

        item = parsed_item("armr_tagged")

        assert_equal %w[flightReady drak_ironclad], item["tags"]
        assert_equal %w[drak_ironclad], item["required_tags"]
      end

      test "carries no tags rather than an empty string for an item with none" do
        write_item("armr_untagged", name: "@item_NameUntagged", tags: " ")

        assert_empty parsed_item("armr_untagged")["tags"]
      end

      test "keeps a livery whose colour is light" do
        write_item("paint_valkyrie_invictus_light_grey", name: "@item_NameValkyrie", category: "paints")

        assert_equal "paint_valkyrie_invictus_light_grey", parsed_item("paint_valkyrie_invictus_light_grey")["key"]
      end

      test "still drops a light fitted into a hull" do
        write_item("controller_light", name: "@item_NameLight", category: "controller")
        @parser.all

        assert_not File.exist?("#{@base_folder}/parsed/test/items/controller_light.json")
      end

      test "reads the armor's signature multipliers off its params" do
        write_item(
          "armr_signals",
          name: "@item_NameSignals",
          components: <<~XML
            <SCItemVehicleArmorParams signalInfrared="1.13" signalElectromagnetic="1.09" signalCrossSection="1.05" />
          XML
        )

        type_data = parsed_item("armr_signals")["type_data"]

        assert_in_delta 1.13, type_data["signal_infrared"]
        assert_in_delta 1.09, type_data["signal_electromagnetic"]
        assert_in_delta 1.05, type_data["signal_cross_section"]
      end

      test "reads a mount's turn rate per axis off its joints" do
        write_turret("mount_gimbal_s3", yaw_speed: 80, pitch_speed: 60)

        type_data = parsed_item("mount_gimbal_s3")["type_data"]

        assert_in_delta 80.0, type_data["yaw_speed"]
        assert_in_delta 60.0, type_data["pitch_speed"]
        assert_nil type_data["control"]
      end

      test "leaves a slaved joint out of the turn rate" do
        write_turret("slaved_turret", yaw_speed: 35, pitch_speed: 35, extra_joints: <<~XML)
          <SCItemTurretJointMovementParams jointName="follower" slavedOnly="1">
            <yawAxis>
              <SCItemTurretJointMovementAxisParams speed="200" />
            </yawAxis>
          </SCItemTurretJointMovementParams>
        XML

        assert_in_delta 35.0, parsed_item("slaved_turret")["type_data"]["yaw_speed"]
      end

      test "reads no turn rate for an axis only a slaved joint turns" do
        write_item("slaved_only", name: "@item_Nameslaved_only", category: "turret", type: "Turret", sub_type: "GunTurret", components: <<~XML)
          <SCItemTurretParams>
            <movementList>
              <SCItemTurretJointMovementParams jointName="follower" slavedOnly="1">
                <yawAxis>
                  <SCItemTurretJointMovementAxisParams speed="200" />
                </yawAxis>
              </SCItemTurretJointMovementParams>
            </movementList>
          </SCItemTurretParams>
        XML

        assert_nil parsed_item("slaved_only")["type_data"]["yaw_speed"]
      end

      test "reads a mount's fixed angle limits per axis" do
        write_turret("gimbal_limits",
          yaw_limits: '<SCItemTurretStandardAngleLimitParams LowestAngle="-80" HighestAngle="80" />',
          pitch_limits: '<SCItemTurretStandardAngleLimitParams LowestAngle="-20" HighestAngle="20" />')

        type_data = parsed_item("gimbal_limits")["type_data"]

        assert_in_delta(-80.0, type_data["min_yaw"])
        assert_in_delta 80.0, type_data["max_yaw"]
        assert_in_delta(-20.0, type_data["min_pitch"])
        assert_in_delta 20.0, type_data["max_pitch"]
        assert_nil type_data["yaw_limits_vary"]
        assert_nil type_data["pitch_limits_vary"]
      end

      test "keeps the widest range of a limit that changes with rotation" do
        write_turret("bubble_limits", pitch_limits: <<~XML)
          <SCItemTurretCustomAngleLimitParams RelativeJointName="yaw_part">
            <AngleLimits>
              <SCItemTurretCustomAngleLimit TurretRotation="0" LowestAngle="-85" HighestAngle="0" />
              <SCItemTurretCustomAngleLimit TurretRotation="100" LowestAngle="-85" HighestAngle="-15" />
            </AngleLimits>
            <limitOverwrites>
              <SCItemTurretCustomAngleLimitTagOverwriteParams limiterTag="00000000-0000-0000-0000-000000000002">
                <AngleLimits>
                  <SCItemTurretCustomAngleLimit TurretRotation="0" LowestAngle="-89" HighestAngle="89" />
                </AngleLimits>
              </SCItemTurretCustomAngleLimitTagOverwriteParams>
            </limitOverwrites>
          </SCItemTurretCustomAngleLimitParams>
        XML

        type_data = parsed_item("bubble_limits")["type_data"]

        assert_in_delta(-85.0, type_data["min_pitch"])
        assert_in_delta 0.0, type_data["max_pitch"]
        assert type_data["pitch_limits_vary"]
      end

      test "never joins the ends of two rotations into a full turn" do
        write_turret("half_turns", yaw_limits: <<~XML)
          <SCItemTurretCustomAngleLimitParams RelativeJointName="pitch_part">
            <AngleLimits>
              <SCItemTurretCustomAngleLimit TurretRotation="0" LowestAngle="-180" HighestAngle="0" />
              <SCItemTurretCustomAngleLimit TurretRotation="100" LowestAngle="0" HighestAngle="150" />
            </AngleLimits>
          </SCItemTurretCustomAngleLimitParams>
        XML

        type_data = parsed_item("half_turns")["type_data"]

        assert_in_delta(-180.0, type_data["min_yaw"])
        assert_in_delta 0.0, type_data["max_yaw"]
        assert type_data["yaw_limits_vary"]
      end

      test "describes an axis two joints share by the wider one" do
        write_turret("cradle_yaw",
          yaw_limits: '<SCItemTurretStandardAngleLimitParams LowestAngle="-180" HighestAngle="180" />',
          extra_joints: <<~XML)
            <SCItemTurretJointMovementParams jointName="cradle_yaw" slavedOnly="0">
              <yawAxis>
                <SCItemTurretJointMovementAxisParams speed="40">
                  <angleLimits><SCItemTurretStandardAngleLimitParams LowestAngle="-75" HighestAngle="75" /></angleLimits>
                </SCItemTurretJointMovementAxisParams>
              </yawAxis>
            </SCItemTurretJointMovementParams>
          XML

        type_data = parsed_item("cradle_yaw")["type_data"]

        assert_in_delta(-180.0, type_data["min_yaw"])
        assert_in_delta 180.0, type_data["max_yaw"]
        assert_nil type_data["yaw_limits_vary"]
      end

      test "marks a point-defence turret by a tag written with its prefix" do
        write_turret("pdc_tagged", tags: "$flightReady $PDC")

        assert_equal "pds", parsed_item("pdc_tagged")["type_data"]["control"]
      end

      test "marks a turret aimed from a remote seat" do
        write_turret("remote_turret", remote: true)

        assert_equal "remote", parsed_item("remote_turret")["type_data"]["control"]
      end

      test "marks a turret with its own seat as manned" do
        write_turret("manned_turret", type: "TurretBase", sub_type: "MannedTurret")

        assert_equal "manned", parsed_item("manned_turret")["type_data"]["control"]
      end

      test "marks a point-defence turret as such, even though it is remote" do
        write_turret("pdc_turret", sub_type: "PDCTurret", remote: true)

        assert_equal "pds", parsed_item("pdc_turret")["type_data"]["control"]
      end

      test "reads a missile's lock cone, flight phases and fuse" do
        write_item("misl_probe", name: "@item_Namemisl_probe", category: "weapons", components: <<~XML)
          <SCItemMissileParams maxLifetime="15" armTime="1.5" explosionSafetyDistance="5">
            <targetingParams trackingSignalType="Infrared" trackingSignalMin="15" lockTime="0.5" lockingAngle="60"
              lockRangeMin="1700" lockRangeMax="10000" signalResilienceMin="1" signalResilienceMax="1.7" allowDumbFiring="1" />
            <GCSParams linearSpeed="1372" boostPhaseDuration="2" terminalPhaseEngagementTime="1"
              terminalPhaseEngagementAngle="45" fuelTankSize="30" />
            <explosionParams minRadius="3" maxRadius="5">
              <damage><DamageInfo DamagePhysical="650" /></damage>
            </explosionParams>
          </SCItemMissileParams>
        XML

        type_data = parsed_item("misl_probe")["type_data"]

        assert_in_delta 60.0, type_data["lock_angle"]
        assert_in_delta 1.7, type_data["signal_resilience_max"]
        assert type_data["dumbfire"]
        assert_in_delta 2.0, type_data["boost_phase_duration"]
        assert_in_delta 1.0, type_data["terminal_phase_time"]
        assert_in_delta 30.0, type_data["fuel_tank_size"]
        assert_in_delta 1.5, type_data["arm_time"]
        assert_in_delta 5.0, type_data["safety_distance"]
        assert_in_delta 3.0, type_data["blast_radius_min"]
        assert_in_delta 5.0, type_data["blast_radius_max"]
        assert_in_delta 20_580.0, type_data["range"]
      end

      test "reads a bomb's warhead, fuse and drop angle" do
        write_item("bomb_probe", name: "@item_Namebomb_probe", category: "weapons", components: <<~XML)
          <SCItemBombParams maxLifetime="300" armTime="3" explosionSafetyDistance="50" maximumDropAngleFromFlatFlight="90">
            <explosionParams minRadius="100" maxRadius="100">
              <damage><DamageInfo DamagePhysical="22346" DamageEnergy="24356" /></damage>
            </explosionParams>
          </SCItemBombParams>
        XML

        type_data = parsed_item("bomb_probe")["type_data"]

        assert_in_delta 22_346.0, type_data["damage_per_shot"]["physical"]
        assert_in_delta 24_356.0, type_data["damage_per_shot"]["energy"]
        assert_in_delta 90.0, type_data["max_drop_angle"]
        assert_in_delta 3.0, type_data["arm_time"]
        assert_in_delta 100.0, type_data["blast_radius_max"]
      end

      test "reads no warhead from an explosion whose damage is not a block" do
        write_item("bomb_blank", name: "@item_Namebomb_blank", category: "weapons", components: <<~XML)
          <SCItemBombParams armTime="3">
            <explosionParams minRadius="10" maxRadius="10"><damage>none</damage></explosionParams>
          </SCItemBombParams>
        XML

        type_data = parsed_item("bomb_blank")["type_data"]

        assert_nil type_data["damage_per_shot"]
        assert_in_delta 3.0, type_data["arm_time"]
      end

      test "reads a rack's launch delay and whether it ignites on the pylon" do
        write_item("mrck_probe", name: "@item_Namemrck_probe", category: "missile_racks", components: <<~XML)
          <SCItemMissileRackParams launchDelay="0.125" igniteOnPylon="0" />
        XML

        type_data = parsed_item("mrck_probe")["type_data"]

        assert_in_delta 0.125, type_data["launch_delay"]
        refute type_data["ignite_on_pylon"]
      end

      test "reads a component's health, mass, repair and distortion into its durability" do
        write_item("qdrv_probe", name: "@item_Nameqdrv_probe", components: <<~XML)
          <SEntityPhysicsControllerParams>
            <PhysType>
              <SEntityRigidPhysicsControllerParams Mass="630" />
            </PhysType>
          </SEntityPhysicsControllerParams>
          <SHealthComponentParams Health="410">
            <DamageResistances>
              <DamageResistance>
                <PhysicalResistance Multiplier="0.85" />
                <ThermalResistance Multiplier="0.1" />
              </DamageResistance>
            </DamageResistances>
          </SHealthComponentParams>
          <ItemResourceComponentParams>
            <selfRepair maxRepairCount="1" timeToRepair="56" healthRatio="0.2" />
          </ItemResourceComponentParams>
          <SDistortionParams DecayDelay="3" DecayRate="233.3333" Maximum="3500" WarningRatio="0.75" RecoveryRatio="0" />
        XML

        durability = parsed_item("qdrv_probe")["durability"]

        assert_in_delta 410.0, durability["health"]
        assert_in_delta 630.0, durability["mass"]
        assert_equal(
          {"physical" => 0.85, "energy" => 1.0, "distortion" => 1.0, "thermal" => 0.1, "biochemical" => 1.0, "stun" => 1.0},
          durability["resistances"]
        )
        assert_equal({"time" => 56.0, "health_ratio" => 0.2, "max_repairs" => 1}, durability["self_repair"])
        assert_in_delta 3500.0, durability.dig("distortion", "maximum")
        assert_in_delta 0.75, durability.dig("distortion", "warning_ratio")
      end

      test "carries no distortion for an item the game never distorts" do
        write_item("armr_plain", name: "@item_Namearmr_plain", components: '<SHealthComponentParams Health="100" />')

        durability = parsed_item("armr_plain")["durability"]

        assert_equal({"health" => 100.0}, durability.except("resistances"))
        assert_equal [1.0], durability["resistances"].values.uniq
      end

      test "reads how long a quantum drive stays interdicted, in both modes" do
        write_item("qdrv_probe", name: "@item_Nameqdrv_probe", category: "quantumdrive", components: <<~XML)
          <SCItemQuantumDriveParams disconnectRange="34693">
            <params driveSpeed="263400000" engageSpeed="84000000" interdictionEffectTime="2.6" calibrationRate="1000" spoolUpTime="7.3" />
            <splineJumpParams driveSpeed="400000" stageOneAccelRate="250" stageTwoAccelRate="50000" interdictionEffectTime="5" spoolUpTime="6" cooldownTime="21.6" />
          </SCItemQuantumDriveParams>
        XML

        type_data = parsed_item("qdrv_probe")["type_data"]

        assert_in_delta 2.6, type_data["interdiction_effect_time"]
        assert_in_delta 5.0, type_data["spline_jump_params"]["interdiction_effect_time"]
        assert_in_delta 34_693.0, type_data["disconnect_range"]
      end

      test "reads a jump drive's tunnel flight from the record it points at" do
        tuning_folder = "#{@raw_path}/#{::ScData::Parser::BaseParser::FOUNDRY_PATH}/entities/scitem/ships/jumpdrive/jumpdriveflighttuning"
        FileUtils.mkdir_p(tuning_folder)
        File.write("#{tuning_folder}/jumpdriveflighttuning_s04.xml", <<~XML)
          <JumpDriveFlightParams.JumpDriveFlightTuning_S04 respoolTime="3" exitRecoverySpeed="200" __ref="00000000-0000-0000-0000-0000000f1172">
            <linear maxSpeed="1300" />
          </JumpDriveFlightParams.JumpDriveFlightTuning_S04>
        XML

        write_item("jdrv_probe", name: "@item_Namejdrv_probe", category: "jumpdrive", components: <<~XML)
          <SCItemJumpDriveParams alignmentRate="0.2" tuningRate="0.26" flightTuning="00000000-0000-0000-0000-0000000f1172" />
        XML

        type_data = parsed_item("jdrv_probe")["type_data"]

        assert_in_delta 200.0, type_data["exit_speed"]
        assert_in_delta 1300.0, type_data["max_tunnel_speed"]
        assert_in_delta 3.0, type_data["respool_time"]
      end

      test "reads a flight controller's speeds, rotation and boosted rotation" do
        write_flight_controller("ctrl_flight")

        type_data = parsed_item("ctrl_flight")["type_data"]

        assert_in_delta 262.0, type_data["scm_speed"]
        assert_in_delta 610.0, type_data["scm_speed_boosted"]
        assert_in_delta 1425.0, type_data["max_speed"]
        assert_equal({"pitch" => 53.0, "yaw" => 48.0, "roll" => 190.0}, type_data["angular_velocity"])
        assert_in_delta 63.6, type_data["boosted_angular_velocity"]["pitch"]
        assert_in_delta 228.0, type_data["boosted_angular_velocity"]["roll"]
      end

      test "reads the boost capacitor off the block that carries a ship's own tuning" do
        write_flight_controller("ctrl_capacitor")

        capacitor = parsed_item("ctrl_capacitor")["type_data"]["boost_capacitor"]

        assert_in_delta 25.0, capacitor["capacity"]
        assert_in_delta 0.75, capacitor["regen_per_second"]
        assert_in_delta 1.1, capacitor["regen_delay"]
        assert_in_delta 1.0, capacitor["idle_cost"]
        assert_in_delta 0.4, capacitor["ramp_up_time"]
        assert_in_delta 0.2, capacitor["ramp_down_time"]
      end

      test "carries no boost capacitor for a controller without an afterburner" do
        write_item("ctrl_no_boost", name: "@item_Namectrl_no_boost", category: "controller", type: "FlightController", components: <<~XML)
          <IFCSParams scmSpeed="100" boostSpeedForward="200" boostSpeedBackward="50" maxSpeed="900">
            <maxAngularVelocity x="10" y="20" z="30" />
          </IFCSParams>
        XML

        assert_nil parsed_item("ctrl_no_boost")["type_data"]["boost_capacitor"]
      end

      private def write_flight_controller(key)
        write_item(key, name: "@item_Name#{key}", category: "controller", type: "FlightController", components: <<~XML)
          <IFCSParams scmSpeed="262" boostSpeedForward="610" boostSpeedBackward="280" maxSpeed="1425">
            <afterburnerNew capacitorMax="20" capacitorRegenPerSec="0.75" capacitorRegenDelayAfterUse="0.2" afterburnerRampUpTime="0.6" afterburnerRampDownTime="0.3">
              <afterburnAngVelocityMultiplier x="1.15" y="1" z="1.15" />
            </afterburnerNew>
            <maxAngularVelocity x="53" y="190" z="48" />
            <afterburner capacitorMax="25" capacitorRegenPerSec="0.75" capacitorRegenDelayAfterUse="1.1" capacitorAfterburnerIdleCost="1" afterburnerRampUpTime="0.4" afterburnerRampDownTime="0.2">
              <afterburnAngVelocityMultiplier x="1.2" y="1.2" z="1.2" />
            </afterburner>
          </IFCSParams>
        XML
      end

      test "reads which signatures a radar picks up passively and actively, and its ground-vehicle penalty" do
        groups_folder = "#{@raw_path}/#{::ScData::Parser::BaseParser::FOUNDRY_PATH}/radarsystem"
        FileUtils.mkdir_p(groups_folder)
        File.write("#{groups_folder}/radarcontactgroups.records.xml", <<~XML)
          <RadarContactGroupDefinition.RadarContactGroups>
            <RadarContactGroupEntry.00000000-0000-0000-0000-00000000a001 name="GroundVehicle" __type="RadarContactGroupEntry" __ref="00000000-0000-0000-0000-00000000a001" />
          </RadarContactGroupDefinition.RadarContactGroups>
        XML

        write_item("radr_probe", name: "@item_Nameradr_probe", category: "radar", components: <<~XML)
          <SCItemRadarComponentParams>
            <signatureDetection>
              <SCItemRadarSignatureDetection sensitivity="0.75" piercing="1" permitPassiveDetection="1" permitActiveDetection="1" />
              <SCItemRadarSignatureDetection sensitivity="0.75" piercing="0.25" permitPassiveDetection="1" permitActiveDetection="1" />
              <SCItemRadarSignatureDetection sensitivity="0.5" piercing="0.25" permitPassiveDetection="0" permitActiveDetection="1" />
            </signatureDetection>
            <sensitivityModifiers>
              <SCItemRadarSensitivityModifier sensitivityAddition="-0.65">
                <modifierType>
                  <SCItemRadarSensitivityModifierTypeContactGroups>
                    <contactGroups><Reference value="00000000-0000-0000-0000-00000000a001" /></contactGroups>
                  </SCItemRadarSensitivityModifierTypeContactGroups>
                </modifierType>
              </SCItemRadarSensitivityModifier>
            </sensitivityModifiers>
            <aimAssist distanceMinAssignment="630" distanceMaxAssignment="632.5" outsideRangeBufferDistance="80" />
          </SCItemRadarComponentParams>
        XML

        type_data = parsed_item("radr_probe")["type_data"]

        assert_equal({"sensitivity" => 0.5, "piercing" => 0.25, "passive" => false, "active" => true}, type_data.dig("signature_detection", "cs"))
        assert_equal([{"sensitivity_addition" => -0.65, "contact_groups" => ["GroundVehicle"]}], type_data["contact_sensitivity"])
        assert_in_delta 80.0, type_data["aim_assist_buffer"]
      end

      test "keeps every sensitivity modifier a radar carries, with all its contact groups" do
        groups_folder = "#{@raw_path}/#{::ScData::Parser::BaseParser::FOUNDRY_PATH}/radarsystem"
        FileUtils.mkdir_p(groups_folder)
        File.write("#{groups_folder}/radarcontactgroups.records.xml", <<~XML)
          <RadarContactGroupDefinition.RadarContactGroups>
            <RadarContactGroupEntry.00000000-0000-0000-0000-00000000a001 name="GroundVehicle" __type="RadarContactGroupEntry" __ref="00000000-0000-0000-0000-00000000a001" />
            <RadarContactGroupEntry.00000000-0000-0000-0000-00000000a002 name="Person" __type="RadarContactGroupEntry" __ref="00000000-0000-0000-0000-00000000a002" />
          </RadarContactGroupDefinition.RadarContactGroups>
        XML

        modifier = ->(addition, *refs) {
          references = refs.map { |ref| %(<Reference value="#{ref}" />) }.join
          <<~XML
            <SCItemRadarSensitivityModifier sensitivityAddition="#{addition}">
              <modifierType>
                <SCItemRadarSensitivityModifierTypeContactGroups>
                  <contactGroups>#{references}</contactGroups>
                </SCItemRadarSensitivityModifierTypeContactGroups>
              </modifierType>
            </SCItemRadarSensitivityModifier>
          XML
        }

        write_item("radr_multi", name: "@item_Nameradr_multi", category: "radar", components: <<~XML)
          <SCItemRadarComponentParams>
            <sensitivityModifiers>
              #{modifier.call("-0.5", "00000000-0000-0000-0000-00000000a001", "00000000-0000-0000-0000-00000000a002")}
              #{modifier.call("0.25", "00000000-0000-0000-0000-00000000ffff")}
            </sensitivityModifiers>
          </SCItemRadarComponentParams>
        XML

        assert_equal [
          {"sensitivity_addition" => -0.5, "contact_groups" => ["GroundVehicle", "Person"]},
          {"sensitivity_addition" => 0.25, "contact_groups" => ["00000000-0000-0000-0000-00000000ffff"]}
        ], parsed_item("radr_multi")["type_data"]["contact_sensitivity"]
      end

      test "reads the fuel a thruster draws from the ship's fuel network" do
        write_item("thruster_rn", name: "@item_Namethruster_rn", category: "thrusters", components: <<~XML)
          <SCItemThrusterParams thrustCapacity="3800000" fuelBurnRatePer10KNewton="0.03125" thrusterType="Retro">
            <fuelBurnRatePer10KNewtonRN>
              <SStandardResourceUnit standardResourceUnits="1.274E-06" />
            </fuelBurnRatePer10KNewtonRN>
          </SCItemThrusterParams>
        XML
        write_item("thruster_old", name: "@item_Namethruster_old", category: "thrusters", components: <<~XML)
          <SCItemThrusterParams thrustCapacity="1000" fuelBurnRatePer10KNewton="0.05" thrusterType="Main" />
        XML

        assert_in_delta 1.274e-06, parsed_item("thruster_rn")["type_data"]["fuel_burn_scu_per10_k_newton"]
        assert_nil parsed_item("thruster_old")["type_data"]["fuel_burn_scu_per10_k_newton"]
      end

      test "reads a flex thruster's vectoring range and a VTOL-only thruster" do
        write_item("thruster_flex", name: "@item_Namethruster_flex", category: "thrusters", components: <<~XML)
          <SCItemThrusterParams thrustCapacity="1282107" fuelBurnRatePer10KNewton="0.05" thrusterType="Retro" onlyActiveInVTOL="1">
            <gimbal isFlex="1">
              <pitchAxis angleMin="-90" angleMax="90" />
              <yawAxis angleMin="-30" angleMax="30" />
            </gimbal>
          </SCItemThrusterParams>
        XML
        write_item("thruster_fixed", name: "@item_Namethruster_fixed", category: "thrusters", components: <<~XML)
          <SCItemThrusterParams thrustCapacity="1000" fuelBurnRatePer10KNewton="0.05" thrusterType="Main" onlyActiveInVTOL="0">
            <gimbal isFlex="0">
              <pitchAxis angleMin="-10" angleMax="10" />
            </gimbal>
          </SCItemThrusterParams>
        XML

        flex = parsed_item("thruster_flex")["type_data"]
        fixed = parsed_item("thruster_fixed")["type_data"]

        assert flex["vtol_only"]
        assert_equal({"min_pitch" => -90.0, "max_pitch" => 90.0, "min_yaw" => -30.0, "max_yaw" => 30.0}, flex["gimbal"])
        assert_nil fixed["vtol_only"]
        assert_nil fixed["gimbal"]
      end

      test "reads how much air a life-support unit makes" do
        write_item("lfsp_probe", name: "@item_Namelfsp_probe", category: "lifesupport", components: <<~XML)
          <ItemResourceComponentParams>
            <states>
              <ItemResourceState name="Online">
                <deltas>
                  <ItemResourceDeltaConversion minimumConsumptionFraction="0.4">
                    <consumption resource="Power"><resourceAmountPerSecond><SPowerSegmentResourceUnit units="1" /></resourceAmountPerSecond></consumption>
                    <generation resource="LifeSupport"><resourceAmountPerSecond><SStandardResourceUnit standardResourceUnits="0.05" /></resourceAmountPerSecond></generation>
                  </ItemResourceDeltaConversion>
                </deltas>
              </ItemResourceState>
            </states>
          </ItemResourceComponentParams>
        XML

        type_data = parsed_item("lfsp_probe")["type_data"]

        assert_in_delta 0.05, type_data["life_support_generation"]
        assert_in_delta 1.0, type_data["power_consumption"]
      end

      test "carries a gun's gimbal-mode fire-rate penalty, and a spread change only where every entry agrees" do
        write_weapon_record("weapongimbalmodemodifiers", "gimbal_default", <<~XML)
          <weaponGimbalModeModifiers>
            <SWeaponModifierParams><weaponStats fireRateMultiplier="0.85"><spreadModifier minMultiplier="0.5" maxMultiplier="0.5" /></weaponStats></SWeaponModifierParams>
            <SWeaponModifierParams><weaponStats fireRateMultiplier="0.85"><spreadModifier minMultiplier="1" maxMultiplier="1" /></weaponStats></SWeaponModifierParams>
          </weaponGimbalModeModifiers>
        XML
        write_record_gun("gimbal_gun", gimbal: "gimbal_default")

        gimbal_mode = parsed_item("gimbal_gun")["type_data"]["gimbal_mode"]

        assert_in_delta 0.85, gimbal_mode["fire_rate_multiplier"]
        assert_nil gimbal_mode["spread_min_multiplier"]
        assert_nil gimbal_mode["spread_max_multiplier"]
      end

      test "carries no gimbal-mode penalty for a record that does not resolve" do
        write_record_gun("unresolved_gun", gimbal: "missing")

        assert_nil parsed_item("unresolved_gun")["type_data"]["gimbal_mode"]
      end

      test "reads a gun's aim-assist cone off its aimable-angles record" do
        write_weapon_record("weaponaimableangles", "aim_high", "", attributes: 'maxNudgeAngle="2.25" innerThresholdAngle="0" outerThresholdAngle="3" closeDistanceMaxRange="150" closeDistanceMinRange="75" closeDistanceOuterAngle="16" closeDistanceInnerAngle="8"')
        write_record_gun("assisted_gun", aim: "aim_high")

        assist = parsed_item("assisted_gun")["type_data"]["aim_assist"]

        assert_in_delta 2.25, assist["nudge_angle"]
        assert_in_delta 3.0, assist["outer_angle"]
        assert_in_delta 75.0, assist["close_range_min"]
        assert_in_delta 150.0, assist["close_range_max"]
        assert_in_delta 16.0, assist["close_outer_angle"]
      end

      test "reads an all-zero aim-assist record as no assist" do
        write_weapon_record("weaponaimableangles", "aim_null", "", attributes: 'maxNudgeAngle="0" innerThresholdAngle="0" outerThresholdAngle="0" closeDistanceMaxRange="0" closeDistanceMinRange="0" closeDistanceOuterAngle="0" closeDistanceInnerAngle="0"')
        write_record_gun("unassisted_gun", aim: "aim_null")

        assert_nil parsed_item("unassisted_gun")["type_data"]["aim_assist"]
      end

      private def record_ref(name)
        Digest::UUID.uuid_v5(Digest::UUID::OID_NAMESPACE, name)
      end

      private def write_weapon_record(folder, name, body, attributes: "")
        path = "#{@raw_path}/#{::ScData::Parser::BaseParser::FOUNDRY_PATH}/entities/scitem/ships/weapons/#{folder}"
        FileUtils.mkdir_p(path)

        File.write("#{path}/#{name}.xml", <<~XML)
          <WeaponRecord.#{name} #{attributes} __ref="#{record_ref(name)}">
            #{body}
          </WeaponRecord.#{name}>
        XML
      end

      private def write_record_gun(key, gimbal: nil, aim: nil)
        references = [
          gimbal && "gimbalModeModifierRecord=\"#{record_ref(gimbal)}\"",
          aim && "aimableAnglesRecord=\"#{record_ref(aim)}\""
        ].compact.join(" ")

        write_item(key, name: "@item_Name#{key}", category: "weapons", type: "WeaponGun", sub_type: "Gun", components: <<~XML)
          <SCItemWeaponComponentParams #{references}>
            <fireActions>
              <SWeaponActionFireSingleParams fireRate="600" heatPerShot="0" />
            </fireActions>
          </SCItemWeaponComponentParams>
        XML
      end

      test "fires a gun no faster than it charges" do
        write_charged_gun("slow_charge_probe", charge_time: "2.5")
        write_charged_gun("quick_charge_probe", charge_time: "0.5")
        write_charged_gun("early_release_probe", charge_time: "2.5", full_charge_only: "0")

        assert_in_delta 24.0, parsed_item("slow_charge_probe")["type_data"]["fire_rate"]
        assert_in_delta 90.0, parsed_item("quick_charge_probe")["type_data"]["fire_rate"]
        assert_in_delta 90.0, parsed_item("early_release_probe")["type_data"]["fire_rate"]
      end

      private def write_charged_gun(key, charge_time:, full_charge_only: "1")
        write_item(key, name: "@item_Name#{key}", category: "weapons", type: "WeaponGun", sub_type: "Gun", components: <<~XML)
          <SCItemWeaponComponentParams>
            <fireActions>
              <SWeaponActionFireChargedParams chargeTime="#{charge_time}" overchargeTime="0" fireOnlyOnFullCharge="#{full_charge_only}">
                <weaponAction>
                  <SWeaponActionFireSingleParams fireRate="90" heatPerShot="0" />
                </weaponAction>
              </SWeaponActionFireChargedParams>
            </fireActions>
          </SCItemWeaponComponentParams>
        XML
      end

      test "reads whether a shield controller runs one bubble or four faces" do
        write_item("controller_shield_quad", name: "@item_Namecontroller_shield_quad", category: "controller", type: "ShieldController", components: <<~XML)
          <SCItemShieldEmitterParams FaceType="Quadrant" MaxReallocation="1" ReconfigurationCooldown="2.5" />
        XML

        type_data = parsed_item("controller_shield_quad")["type_data"]

        assert_equal "quadrant", type_data["face_type"]
        assert_in_delta 1.0, type_data["max_reallocation"]
        assert_in_delta 2.5, type_data["reconfiguration_cooldown"]
      end

      test "reads how many missiles a controller keeps armed and its launch cooldown" do
        write_item("controller_missile_probe", name: "@item_Namecontroller_missile_probe", category: "controller", type: "MissileController", components: <<~XML)
          <SCItemMissileControllerParams lockAngleAtMin="18" lockAngleAtMax="18" maxArmedMissiles="4" launchCooldownTime="4" />
        XML

        type_data = parsed_item("controller_missile_probe")["type_data"]

        assert_equal 4, type_data["max_armed_missiles"]
        assert_in_delta 4.0, type_data["launch_cooldown"]
        assert_in_delta 18.0, type_data["lock_angle"]
      end

      test "reads how a salvage controller fractures and grinds a hull, and the crates it packs" do
        File.write("#{@raw_path}/Data/Localization/english/global.ini", <<~INI)
          items_commodities_ConstructionMaterialsPowder=Construction Rubble
          items_commodities_type_RMC=Recycled Material Composite
        INI
        resources = "#{@raw_path}/#{::ScData::Parser::BaseParser::FOUNDRY_PATH}/resourcetypedatabase"
        FileUtils.mkdir_p(resources)
        File.write("#{resources}/resourcetypedatabase.records.xml", <<~XML)
          <ResourceTypeDatabase>
            <ResourceType.ConstructionMaterialPowder displayName="@items_commodities_ConstructionMaterialsPowder" __type="ResourceType" __ref="powder-ref" />
            <ResourceType.RMC displayName="@items_commodities_type_RMC" __type="ResourceType" __ref="rmc-ref" />
          </ResourceTypeDatabase>
        XML
        write_item("controller_salvage_probe", name: "@item_Namecontroller_salvage_probe", category: "controller", type: "SalvageController", components: <<~XML)
          <SCItemSalvageControllerParams numSupportedSalvageHeads="2" usesCargoGrid="0">
            <scrapingParams>
              <SSalvageScrapingParams scrapingResourceType="rmc-ref" />
            </scrapingParams>
            <structuralParams>
              <SSalvageStructuralParams numFieldSupportersRequired="2" fractureTimePerRadiusMetre="2.496" minFracturableRadius="1" maxFracturableRadius="40.5" minDisintegratableRadius="0" maxDisintegratableRadius="44.55" disintegrationTimePerRadiusMetre="4.368" disintegrationSCUPerCubicMetre="0.0027" disintegrationResourceType="powder-ref" fieldAlignmentMaxSpeedMultiplier="3" fieldAlignmentMaxYieldMultiplier="1.4">
                <fieldEmitterArea />
              </SSalvageStructuralParams>
            </structuralParams>
            <cargoParams>
              <SSalvageCargoParams minCargoBoxSize="1" maxCargoBoxSize="1" boxFillingTimePerSCU="3" />
            </cargoParams>
          </SCItemSalvageControllerParams>
        XML
        @parser = ::ScData::Parser::ItemsParser.new(base_folder: @base_folder, sc_version: "1.0.0", sc_environment: "test")

        assert_equal(
          {
            "heads" => 2,
            "field_supporters_required" => 2,
            "fracture" => {"min_radius" => 1.0, "max_radius" => 40.5, "time_per_metre" => 2.496},
            "disintegration" => {"max_radius" => 44.55, "time_per_metre" => 4.368, "scu_per_cubic_metre" => 0.0027, "resource" => "Construction Rubble"},
            "field_alignment" => {"max_speed_multiplier" => 3.0, "max_yield_multiplier" => 1.4},
            "crates" => {"min_size" => 1, "max_size" => 1, "fill_time_per_scu" => 3.0},
            "scraping_resource" => "Recycled Material Composite",
            "salvage_controller" => true
          },
          parsed_item("controller_salvage_probe")["type_data"]
        )
      end

      test "reads what a decoy presents to a seeker and how long it burns" do
        write_countermeasure("cml_flare_probe", <<~XML, lifetime: 12)
          <CounterMeasureFlareParams StartInfrared="50000" EndInfrared="20000" StartElectromagnetic="60000" EndElectromagnetic="60000" StartCrossSection="1000" EndCrossSection="1000" />
        XML

        countermeasure = parsed_item("cml_flare_probe")["type_data"]["countermeasure"]

        assert_equal "decoy", countermeasure["kind"]
        assert_in_delta 12.0, countermeasure["lifetime"]
        assert_equal({"start" => 50000.0, "end" => 20000.0}, countermeasure["infrared"])
        assert_in_delta 1000.0, countermeasure["cross_section"]["start"]
        assert_nil countermeasure["spawn_delay"]
      end

      test "reads a noise cloud's lifetime off the cloud, not the canister" do
        write_countermeasure("cml_chaff_probe", <<~XML, lifetime: 0.8)
          <CounterMeasureChaffParams volumeSpawnDelay="1" volumeLifetime="8" StartInfrared="30000" EndInfrared="30000" StartElectromagnetic="30000" EndElectromagnetic="30000" StartCrossSection="20000" EndCrossSection="20000" />
        XML

        countermeasure = parsed_item("cml_chaff_probe")["type_data"]["countermeasure"]

        assert_equal "noise", countermeasure["kind"]
        assert_in_delta 8.0, countermeasure["lifetime"]
        assert_in_delta 1.0, countermeasure["spawn_delay"]
      end

      private def write_countermeasure(key, params, lifetime:)
        ref = Digest::UUID.uuid_v5(Digest::UUID::OID_NAMESPACE, key)
        folder = "#{@raw_path}/#{::ScData::Parser::BaseParser::FOUNDRY_PATH}/ammoparams/vehicle"
        FileUtils.mkdir_p(folder)

        File.write("#{folder}/#{key}_ammo.xml", <<~XML)
          <AmmoParams.#{key} lifetime="#{lifetime}" speed="180" __ref="#{ref}">
            <projectileParams>
              <CounterMeasureProjectileParams>
                <typeParams>#{params}</typeParams>
              </CounterMeasureProjectileParams>
            </projectileParams>
          </AmmoParams.#{key}>
        XML

        write_item(key, name: "@item_Name#{key}", category: "countermeasures", type: "WeaponDefensive", sub_type: "CountermeasureLauncher", components: <<~XML)
          <SCItemWeaponComponentParams>
            <fireActions>
              <SWeaponActionFireSingleParams fireRate="50" heatPerShot="0" />
            </fireActions>
          </SCItemWeaponComponentParams>
          <SAmmoContainerComponentParams maxAmmoCount="20" ammoParamsRecord="#{ref}" />
        XML
      end

      private def write_turret(key, yaw_speed: 50, pitch_speed: 50, type: "Turret", sub_type: "GunTurret", remote: false, tags: nil, extra_joints: "", yaw_limits: nil, pitch_limits: nil)
        remote_params = remote ? "<remoteTurret><SCItemTurretRemoteParams remoteCamera=\"00000000-0000-0000-0000-000000000001\" /></remoteTurret>" : ""

        write_item(key, name: "@item_Name#{key}", category: "turret", type:, sub_type:, tags:, components: <<~XML)
          <SCItemTurretParams rotationStyle="SingleAxis">
            <movementList>
              <SCItemTurretJointMovementParams jointName="yaw_part" slavedOnly="0">
                <yawAxis>
                  <SCItemTurretJointMovementAxisParams speed="#{yaw_speed}">
                    <angleLimits>#{yaw_limits}</angleLimits>
                  </SCItemTurretJointMovementAxisParams>
                </yawAxis>
              </SCItemTurretJointMovementParams>
              <SCItemTurretJointMovementParams jointName="pitch_part" slavedOnly="0">
                <pitchAxis>
                  <SCItemTurretJointMovementAxisParams speed="#{pitch_speed}">
                    <angleLimits>#{pitch_limits}</angleLimits>
                  </SCItemTurretJointMovementAxisParams>
                </pitchAxis>
              </SCItemTurretJointMovementParams>
              #{extra_joints}
            </movementList>
            #{remote_params}
          </SCItemTurretParams>
        XML
      end

      test "carries the sub types a mount's port restricts a gun to" do
        write_item("mount_with_gun_port", name: "@item_Namemount_with_gun_port", category: "turret", type: "Turret", sub_type: "GunTurret", components: <<~XML)
          <SItemPortContainerComponentParams>
            <Ports>
              <SItemPortDef Name="hardpoint_class_2" MinSize="1" MaxSize="1">
                <Types>
                  <SItemPortDefTypes Type="WeaponGun">
                    <SubTypes><Enum value="Gun" /></SubTypes>
                  </SItemPortDefTypes>
                </Types>
              </SItemPortDef>
            </Ports>
          </SItemPortContainerComponentParams>
        XML

        port = parsed_item("mount_with_gun_port")["loadout"].sole

        assert_equal ["WeaponGun"], port["types"]
        assert_equal({"WeaponGun" => ["Gun"]}, port["sub_types"])
      end

      test "reads a gun's spread off its projectile launcher" do
        write_gun("scatter_spread", spread: '<spreadParams min="4" max="6" firstAttack="0.5" attack="0.45" decay="0.6" />')

        spread = parsed_item("scatter_spread")["type_data"]["spread"]

        assert_in_delta 4.0, spread["min"]
        assert_in_delta 6.0, spread["max"]
        assert_in_delta 0.5, spread["first_attack"]
        assert_in_delta 0.45, spread["attack"]
        assert_in_delta 0.6, spread["decay"]
      end

      test "carries no spread for a gun whose launcher declares none" do
        write_gun("no_spread")

        assert_nil parsed_item("no_spread")["type_data"]["spread"]
      end

      test "reads the damage a distortion gun's round sets off on impact" do
        ref = write_ammo("distortion_probe", impact: {energy: 0.000245}, blast: {energy: 0.0001, distortion: 25.7})
        write_gun("distortion_probe", ammo_ref: ref)

        damage = parsed_item("distortion_probe")["type_data"]["damage_per_shot"]

        assert_in_delta 25.7, damage["distortion"]
        assert_equal 0.0, damage["energy"]
      end

      test "leaves out the blast of a round that deals real damage on impact" do
        ref = write_ammo("cannon_probe", impact: {physical: 39_960}, blast: {physical: 13_500})
        write_gun("cannon_probe", ammo_ref: ref)

        assert_in_delta 39_960.0, parsed_item("cannon_probe")["type_data"]["damage_per_shot"]["physical"]
      end

      test "leaves out a blast the round does not set off on impact" do
        ref = write_ammo("airburst_probe", impact: {physical: 0.5}, blast: {physical: 500}, explode_on_impact: "0")
        write_gun("airburst_probe", ammo_ref: ref)

        assert_in_delta 0.5, parsed_item("airburst_probe")["type_data"]["damage_per_shot"]["physical"]
      end

      test "reads a round that carries no blast" do
        ref = write_ammo("plain_probe", impact: {energy: 43.65})
        write_gun("plain_probe", ammo_ref: ref)

        assert_in_delta 43.65, parsed_item("plain_probe")["type_data"]["damage_per_shot"]["energy"]
      end

      test "reads when a beam weapon overheats and how it cools" do
        write_item("beam_probe", name: "@item_Namebeam_probe", category: "weapons", type: "WeaponGun", sub_type: "Gun", components: <<~XML)
          <SCItemWeaponComponentParams>
            <connectionParams>
              <simplifiedHeatParams>
                <SWeaponSimplifiedHeatParams overheatTemperature="100" coolingPerSecond="5.5" timeTillCoolingStarts="0.7" overheatFixTime="3.5" />
              </simplifiedHeatParams>
            </connectionParams>
            <fireActions>
              <SWeaponActionFireBeamParams heatPerSecond="7" fullDamageRange="1000" zeroDamageRange="2500" />
            </fireActions>
          </SCItemWeaponComponentParams>
        XML

        beam = parsed_item("beam_probe")["type_data"]

        assert_in_delta 7.0, beam["heat_per_second"]
        assert_equal(
          {"overheat_temperature" => 100.0, "cooling_per_second" => 5.5, "time_till_cooling_starts" => 0.7, "overheat_fix_time" => 3.5},
          beam["heat"]
        )
      end

      private def write_ammo(key, impact:, blast: nil, explode_on_impact: "1")
        ref = Digest::UUID.uuid_v5(Digest::UUID::OID_NAMESPACE, key)
        folder = "#{@raw_path}/#{::ScData::Parser::BaseParser::FOUNDRY_PATH}/ammoparams/vehicle"
        FileUtils.mkdir_p(folder)

        detonation = blast && <<~XML
          <ProjectileDetonationParams explodeOnImpact="#{explode_on_impact}">
            <explosionParams minRadius="15" maxRadius="25"><damage>#{damage_info(**blast)}</damage></explosionParams>
          </ProjectileDetonationParams>
        XML

        File.write("#{folder}/#{key}_ammo.xml", <<~XML)
          <AmmoParams.#{key} lifetime="1" speed="1000" __ref="#{ref}">
            <projectileParams>
              <BulletProjectileParams>
                <detonationParams>#{detonation}</detonationParams>
                <damage>#{damage_info(**impact)}</damage>
              </BulletProjectileParams>
            </projectileParams>
          </AmmoParams.#{key}>
        XML

        ref
      end

      private def damage_info(physical: 0, energy: 0, distortion: 0)
        %(<DamageInfo DamagePhysical="#{physical}" DamageEnergy="#{energy}" DamageDistortion="#{distortion}" DamageThermal="0" DamageBiochemical="0" DamageStun="0" />)
      end

      private def write_gun(key, spread: "", ammo_ref: nil)
        write_item(key, name: "@item_Name#{key}", category: "weapons", type: "WeaponGun", sub_type: "Gun", components: <<~XML)
          <SCItemWeaponComponentParams>
            <fireActions>
              <SWeaponActionFireSingleParams fireRate="750" heatPerShot="0">
                <launchParams>
                  <SProjectileLauncher ammoCost="1" pelletCount="1">
                    #{spread}
                  </SProjectileLauncher>
                </launchParams>
              </SWeaponActionFireSingleParams>
            </fireActions>
          </SCItemWeaponComponentParams>
          #{%(<SAmmoContainerComponentParams maxAmmoCount="0" ammoParamsRecord="#{ammo_ref}" />) if ammo_ref}
        XML
      end

      test "reads a mining laser's power, reach, module slots and modifiers" do
        write_item("mining_laser_probe", name: "@item_Namemining_laser_probe", category: "weapons", type: "WeaponMining", sub_type: "Gun", components: <<~XML)
          <SCItemWeaponComponentParams>
            <fireActions>
              <SWeaponActionFireBeamParams hitType="ElectricArc" fullDamageRange="60" zeroDamageRange="180" chargeUpTime="0.1" chargeDownTime="0.2">
                <damagePerSecond><DamageInfo DamagePhysical="0" DamageEnergy="2340" /></damagePerSecond>
              </SWeaponActionFireBeamParams>
              <SWeaponActionFireBeamParams hitType="Extraction" fullDamageRange="60" zeroDamageRange="180">
                <damagePerSecond><DamageInfo DamagePhysical="0" DamageEnergy="1850" /></damagePerSecond>
              </SWeaponActionFireBeamParams>
            </fireActions>
          </SCItemWeaponComponentParams>
          <SEntityComponentMiningLaserParams throttleMinimum="0.05">
            <miningLaserModifiers>
              <laserInstability><FloatModifierMultiplicative value="-35" /></laserInstability>
              <resistanceModifier><FloatModifierMultiplicative value="25" /></resistanceModifier>
              <optimalChargeWindowRateModifier><FloatModifierMultiplicative value="0" /></optimalChargeWindowRateModifier>
            </miningLaserModifiers>
            <filterParams>
              <filterModifier><FloatModifierMultiplicative value="30" /></filterModifier>
            </filterParams>
          </SEntityComponentMiningLaserParams>
          <SItemPortContainerComponentParams>
            <Ports>
              <SItemPortDef Name="consumable_1"><Types><SItemPortDefTypes Type="MiningModifier" /></Types></SItemPortDef>
              <SItemPortDef Name="consumable_2"><Types><SItemPortDefTypes Type="MiningModifier" /></Types></SItemPortDef>
              <SItemPortDef Name="vent"><Types><SItemPortDefTypes Type="WeaponAttachment" /></Types></SItemPortDef>
            </Ports>
          </SItemPortContainerComponentParams>
        XML

        mining = parsed_item("mining_laser_probe")["type_data"]["mining"]

        assert_in_delta 2340.0, mining["fracture_power_max"]
        assert_in_delta 117.0, mining["fracture_power_min"]
        assert_in_delta 1850.0, mining["extraction_power"]
        assert_in_delta 60.0, mining["optimal_range"]
        assert_in_delta 180.0, mining["max_range"]
        assert_in_delta 0.2, mining["charge_down_time"]
        assert_equal 2, mining["module_slots"]
        assert_equal({"instability" => -35.0, "resistance" => 25.0, "inert_materials" => -30.0}, mining["modifiers"])
      end

      test "reads an active mining module's uses, duration and effect on each beam" do
        write_item("mining_module_active_probe", name: "@item_Namemining_module_active_probe", category: "utility", type: "MiningModifier", sub_type: "Gun", components: <<~XML)
          <EntityComponentAttachableModifierParams activationMethod="ActivateOnDemand" charges="7">
            <modifiers>
              <ItemWeaponModifiersParams fireActionIndex="0">
                <weaponModifier><weaponStats damageMultiplier="1.5" /></weaponModifier>
              </ItemWeaponModifiersParams>
              <ItemWeaponModifiersParams fireActionIndex="1">
                <weaponModifier><weaponStats damageMultiplier="1" /></weaponModifier>
              </ItemWeaponModifiersParams>
              <ItemMiningModifierParams>
                <modifierLifetime><ItemModifierTimedLife lifetime="15" /></modifierLifetime>
                <MiningLaserModifier>
                  <resistanceModifier><FloatModifierMultiplicative value="-15.5" /></resistanceModifier>
                </MiningLaserModifier>
              </ItemMiningModifierParams>
            </modifiers>
          </EntityComponentAttachableModifierParams>
        XML

        type_data = parsed_item("mining_module_active_probe")["type_data"]

        assert type_data["mining_module"]
        assert_equal "active", type_data["activation"]
        assert_equal 7, type_data["charges"]
        assert_in_delta 15.0, type_data["duration"]
        assert_in_delta 50.0, type_data["fracture_power"]
        assert_nil type_data["extraction_power"]
        assert_equal({"resistance" => -15.5}, type_data["modifiers"])
      end

      test "reads a passive mining module's filter as less inert material, and no uses" do
        write_item("mining_module_passive_probe", name: "@item_Namemining_module_passive_probe", category: "utility", type: "MiningModifier", sub_type: "Gun", components: <<~XML)
          <EntityComponentAttachableModifierParams activationMethod="ActivateOnAttach" charges="1">
            <modifiers>
              <ItemWeaponModifiersParams fireActionIndex="1">
                <weaponModifier><weaponStats damageMultiplier="0.85" /></weaponModifier>
              </ItemWeaponModifiersParams>
              <MiningFilterItemModifierParams>
                <filterParams><filterModifier><FloatModifierMultiplicative value="20" /></filterModifier></filterParams>
              </MiningFilterItemModifierParams>
            </modifiers>
          </EntityComponentAttachableModifierParams>
        XML

        type_data = parsed_item("mining_module_passive_probe")["type_data"]

        assert_equal "passive", type_data["activation"]
        assert_nil type_data["charges"]
        assert_nil type_data["duration"]
        assert_in_delta(-15.0, type_data["extraction_power"])
        assert_equal({"inert_materials" => -20.0}, type_data["modifiers"])
      end

      test "reads a salvage modifier's multipliers, and nothing for one that scales nothing" do
        salvage = <<~XML
          <EntityComponentAttachableModifierParams activationMethod="ActivateOnDemand" charges="0">
            <modifiers>
              <ItemWeaponModifiersParams fireActionIndex="0">
                <weaponModifier><weaponStats><salvageModifier salvageSpeedMultiplier="%s" radiusMultiplier="%s" extractionEfficiency="1" /></weaponStats></weaponModifier>
              </ItemWeaponModifiersParams>
            </modifiers>
          </EntityComponentAttachableModifierParams>
        XML
        write_item("salvage_scraper_probe", name: "@item_Namesalvage_scraper_probe", category: "utility", type: "SalvageModifier", components: format(salvage, 0.6, 1.5))
        write_item("salvage_tractor_probe", name: "@item_Namesalvage_tractor_probe", category: "utility", type: "SalvageModifier", components: format(salvage, 1, 1))

        type_data = parsed_item("salvage_scraper_probe")["type_data"]

        assert type_data["salvage_modifier"]
        assert_in_delta 0.6, type_data["salvage_speed"]
        assert_in_delta 1.5, type_data["radius"]
        assert_in_delta 1.0, type_data["extraction_efficiency"]
        tractor = JSON.parse(File.read("#{@base_folder}/parsed/test/items/salvage_tractor_probe.json"))
        assert_nil tractor["type_data"]
      end

      test "reads the temperature model off the physics controller" do
        write_item("qdrv_hot", name: "@item_Nameqdrv_hot", components: temperature_xml(overheat: "1", signature: "1"))

        temperature = parsed_item("qdrv_hot")["temperature"]

        assert_equal(
          {
            "min_cooling_temperature" => 303.0,
            "overheat_temperature" => 383.0,
            "overheat_warning_temperature" => 373.0,
            "overheat_recovery_temperature" => 378.0,
            "misfire_min_temperature" => 380.0,
            "misfire_max_temperature" => 383.0,
            "ir_start_temperature" => 318.0,
            "ir_per_kelvin" => 10.0
          },
          temperature
        )
      end

      test "leaves out the overheat thresholds and IR of an item that uses neither" do
        write_item("powr_cool", name: "@item_Namepowr_cool", components: temperature_xml(overheat: "0", signature: "0"))

        assert_equal({"min_cooling_temperature" => 303.0}, parsed_item("powr_cool")["temperature"])
      end

      test "gives no temperature to an item whose model is switched off" do
        write_item("gun_cold", name: "@item_Namegun_cold", components: temperature_xml(enable: "0", overheat: "1", signature: "1"))

        assert_nil parsed_item("gun_cold")["temperature"]
      end

      test "reads the levels a component starts to misfire at, and its window" do
        write_item("shld_misfire", name: "@item_Nameshld_misfire", components: <<~XML)
          <EntityComponentMisfireParams maxWindowLength="600" minWindowLength="45">
            <triggerConditions>
              <SMisfireStatCondition degradation="1" damage="0.9" heat="0.8" distortion="0.6" />
            </triggerConditions>
          </EntityComponentMisfireParams>
        XML

        assert_equal(
          {"heat" => 0.8, "distortion" => 0.6, "damage" => 0.9, "wear" => 1.0, "min_window" => 45.0, "max_window" => 600.0},
          parsed_item("shld_misfire")["misfire"]
        )
      end

      test "gives no misfire to a component whose block names no stat levels" do
        write_item("batt_misfire", name: "@item_Namebatt_misfire", components: <<~XML)
          <EntityComponentMisfireParams maxWindowLength="120" minWindowLength="15">
            <triggerConditions>
              <SMisfireFunctionalityCondition functionalityMin="0" minTimeForTrigger="60" />
            </triggerConditions>
          </EntityComponentMisfireParams>
        XML

        assert_nil parsed_item("batt_misfire")["misfire"]
      end

      test "reads a quantum drive's heat per jump phase" do
        write_item("qdrv_heat", name: "@item_Nameqdrv_heat", components: <<~XML)
          <SCItemQuantumDriveParams quantumFuelRequirement="1" jumpRange="1" disconnectRange="1">
            <params driveSpeed="1" />
            <heatParams preRampUpThermalEnergyDraw="573" rampUpThermalEnergyDraw="600" inFlightThermalEnergyDraw="6000" rampDownThermalEnergyDraw="600" postRampDownThermalEnergyDraw="573" />
          </SCItemQuantumDriveParams>
        XML

        assert_equal(
          {"pre_ramp_up" => 573.0, "ramp_up" => 600.0, "in_flight" => 6000.0, "ramp_down" => 600.0, "post_ramp_down" => 573.0},
          parsed_item("qdrv_heat")["type_data"]["jump_heat"]
        )
      end

      private def temperature_xml(overheat:, signature:, enable: "1")
        <<~XML
          <SEntityPhysicsControllerParams>
            <PhysType>
              <SEntityRigidPhysicsControllerParams Mass="630">
                <temperature enable="#{enable}" initialTemperature="-1">
                  <signatureParams enable="#{signature}" minimumTemperatureForIR="318" temperatureToIR="10" />
                  <itemResourceParams minCoolingTemperature="303" enableOverheat="#{overheat}" overheatTemperature="383" overheatWarningTemperature="373" overheatRecoveryTemperature="378" />
                  <misfireTemperatureRange minimum="380" maximum="383" />
                </temperature>
              </SEntityRigidPhysicsControllerParams>
            </PhysType>
          </SEntityPhysicsControllerParams>
        XML
      end

      test "carries how many fuses a relay holds and the health of the ones it comes with" do
        write_fuse(health: 150)
        write_relay("relay_2slot", fuses: 2, fitted: true)
        write_relay("relay_empty", fuses: 1, fitted: false)
        write_relay("relay_bare", fuses: 0, fitted: false)

        @parser.all

        assert_equal({"fuses" => {"slots" => 2, "health" => 150.0}}, parsed_item("relay_2slot")["type_data"])
        assert_equal({"fuses" => {"slots" => 1}}, parsed_item("relay_empty")["type_data"])
        assert_nil parsed_item("relay_bare")["type_data"]
      end

      FUSE_REF = "00000000-0000-0000-0000-00000000f05e"

      private def write_fuse(health:)
        folder = "#{@raw_path}/#{::ScData::Parser::BaseParser::FOUNDRY_PATH}/entities/scitem/ships/subitem/fuses"
        FileUtils.mkdir_p(folder)

        File.write("#{folder}/fuse_standard.xml", <<~XML)
          <EntityClassDefinition.fuse_standard __ref="#{FUSE_REF}">
            <Components><SHealthComponentParams Health="#{health}" /></Components>
          </EntityClassDefinition.fuse_standard>
        XML
      end

      private def write_relay(key, fuses:, fitted:)
        ports = (1..fuses).map { |slot| <<~XML }.join
          <SItemPortDef Name="$slot_fuse_0#{slot}" MinSize="0" MaxSize="1">
            <Types><SItemPortDefTypes Type="Misc"><SubTypes><Enum value="Fuse" /></SubTypes></SItemPortDefTypes></Types>
          </SItemPortDef>
        XML
        entries = (1..(fitted ? fuses : 0)).map { |slot|
          %(<SItemPortLoadoutEntryParams itemPortName="$slot_fuse_0#{slot}" entityClassReference="#{FUSE_REF}" />)
        }.join

        write_item(key, name: "@item_Name#{key}", category: "relay", type: "Relay", components: <<~XML)
          <SItemPortContainerComponentParams><Ports>#{ports}</Ports></SItemPortContainerComponentParams>
          <SEntityComponentDefaultLoadoutParams>
            <loadout><SItemPortLoadoutManualParams><entries>#{entries}</entries></SItemPortLoadoutManualParams></loadout>
          </SEntityComponentDefaultLoadoutParams>
        XML
      end

      test "reads the door guns a ship carries and leaves the generic mounts out" do
        write_gun_mount("weaponmount_gun_s1_probe_ship", gun: "probe_gatling_mounted_s1_ship", required_tags: "Probe_Ship")
        write_gun_mount("weaponmount_gun_s1_probe_ground", gun: "probe_gatling_mounted_s1")
        %w[probe_gatling_mounted_s1_ship probe_gatling_mounted_s1].each do |key|
          write_item(key, name: "@item_Name_probe", path: "weapons/weapon_mounted", type: "WeaponGun", sub_type: "Gun")
        end

        mount = parsed_item("weaponmount_gun_s1_probe_ship")

        assert_equal "Gun Mount", mount["name"]
        assert_equal "turret", mount["category"]
        assert_equal({"control" => "manned"}, mount["type_data"])
        assert_equal ["weapon"], mount["loadout"].pluck("name")
        assert_equal ["probe_gatling_mounted_s1_ship"], mount["default_loadout"].pluck("key")
        assert_equal %w[probe_gatling_mounted_s1_ship weaponmount_gun_s1_probe_ship],
          Dir.glob("#{@base_folder}/parsed/test/items/*probe*.json").map { |file| File.basename(file, ".json") }.sort
      end

      private def write_gun_mount(key, gun:, required_tags: nil)
        write_item(key, name: "@LOC_EMPTY", path: "weaponmounts", type: "WeaponMount", sub_type: "WeaponControl", required_tags:, components: <<~XML)
          <SItemPortContainerComponentParams>
            <Ports>
              <SItemPortDef Name="weapon" MinSize="1" MaxSize="1" Flags="uneditable" />
              <SItemPortDef Name="ammo_slot" MinSize="1" MaxSize="1" />
            </Ports>
          </SItemPortContainerComponentParams>
          <SEntityComponentDefaultLoadoutParams>
            <loadout>
              <SItemPortLoadoutManualParams>
                <entries>
                  <SItemPortLoadoutEntryParams itemPortName="weapon" entityClassName="#{gun}" />
                  <SItemPortLoadoutEntryParams itemPortName="ammo_slot" entityClassName="AmmoBox" />
                </entries>
              </SItemPortLoadoutManualParams>
            </loadout>
          </SEntityComponentDefaultLoadoutParams>
        XML
      end

      private def write_item(key, name:, short_name: "@LOC_EMPTY", description: "@LOC_EMPTY", tags: nil, required_tags: nil, category: "armor", path: "ships/#{category}", type: "Armor", sub_type: "UNDEFINED", components: "", attach_extra: "", static: "")
        folder = "#{@raw_path}/#{::ScData::Parser::BaseParser::FOUNDRY_PATH}/entities/scitem/#{path}"

        FileUtils.mkdir_p(folder)

        File.write("#{folder}/#{key}.xml", <<~XML)
          <EntityClassDefinition.#{key} __ref="00000000-0000-0000-0000-00000000beef">
            <StaticEntityClassData>#{static}</StaticEntityClassData>
            <Components>
              <SAttachableComponentParams>
                <AttachDef Type="#{type}" SubType="#{sub_type}" Size="1" Grade="1" Tags="#{tags || key}" RequiredTags="#{required_tags}">
                  <Localization Name="#{name}" ShortName="#{short_name}" Description="#{description}" />
                  #{attach_extra}
                </AttachDef>
              </SAttachableComponentParams>
              #{components}
            </Components>
          </EntityClassDefinition.#{key}>
        XML
      end
    end
  end
end
