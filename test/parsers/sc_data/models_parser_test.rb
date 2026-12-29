# frozen_string_literal: true

require "test_helper"
require "tmpdir"

# A port declares what may sit in it. The default loadout only says what is in
# it today, so neither the sizes a swap may be nor the item types it must be are
# derivable from the loadout alone -- and the two declarations live in different
# files, in different shapes.
module ScData
  module Parser
    class ModelsParserTest < ActiveSupport::TestCase
      DEFINITION_PATH = "scripts/entities/vehicles/implementations/xml/test_bomber.xml"

      setup do
        @base_folder = Dir.mktmpdir
        @raw_path = "#{@base_folder}/raw/1.0.0"

        FileUtils.mkdir_p("#{@raw_path}/Data/Localization/english")
        File.write("#{@raw_path}/Data/Localization/english/global.ini", "")

        write_ship
        write_definition

        @parser = ::ScData::Parser::ModelsParser.new(
          base_folder: @base_folder, sc_version: "1.0.0", sc_environment: "test"
        )
      end

      teardown do
        FileUtils.remove_entry(@base_folder)
      end

      private def ports
        @parser.all

        parsed = JSON.parse(File.read("#{@base_folder}/parsed/test/models/test_bomber.json"))

        parsed["loadout"].index_by { |entry| entry["name"] }
      end

      test "carries the ship's own id, which a contract awards it by" do
        @parser.all

        parsed = JSON.parse(File.read("#{@base_folder}/parsed/test/models/test_bomber.json"))

        assert_equal "00000000-0000-0000-0000-00000000b0b0", parsed["ref"]
      end

      # The port that motivated all of this: an ordnance bay holding an S9
      # torpedo rack, which the files say takes anything from S3 up and is as
      # happy with a bomb rack as with the rack in it.
      test "carries the size range and types a ship's own definition declares" do
        port = ports.fetch("hardpoint_torpedorack")

        assert_equal "3", port["min_size"]
        assert_equal "10", port["max_size"]
        assert_equal ["MissileLauncher", "BombLauncher"], port["types"]
      end

      test "carries the sub types a ship's own definition restricts a type to" do
        port = ports.fetch("hardpoint_torpedorack")

        assert_equal({"MissileLauncher" => ["MissileRack"], "BombLauncher" => ["BombRack"]}, port["sub_types"])
      end

      test "carries the sub types the entity record restricts a type to" do
        assert_equal({"WeaponGun" => ["Gun"]}, ports.fetch("hardpoint_weapon")["sub_types"])
        assert_empty(ports.fetch("hardpoint_relay")["sub_types"])
      end

      # A type and a size are not enough to tell the Eclipse's racks from the
      # Gladiator's -- both are S3-S5 bomb launchers. The shared tag is, and the
      # flags say whether the port may be changed at all.
      test "carries the tags and flags a ship's own definition declares" do
        port = ports.fetch("hardpoint_torpedorack")

        assert_equal ["Eclipse_BombRack"], port["port_tags"]
        assert_equal ["Eclipse_BombRack"], port["required_tags"]
        assert_equal ["editable", "swaponly"], port["flags"]
      end

      test "carries the tags and flags the entity record declares" do
        port = ports.fetch("hardpoint_relay")

        assert_equal ["Relay_Bay"], port["port_tags"]
        assert_equal ["Relay_Bay"], port["required_tags"]
        assert_equal ["uneditable"], port["flags"]
      end

      # The entity record declares a handful of ports of its own rather than in
      # the vehicle definition, so both sources have to be read.
      test "carries what the entity record declares for its own ports" do
        port = ports.fetch("hardpoint_relay")

        assert_equal "0", port["min_size"]
        assert_equal "1", port["max_size"]
        assert_equal ["Relay"], port["types"]
      end

      # `Hash.from_xml` takes a lone `type` attribute for a cast hint, which
      # emptied every port type written without `subtypes`.
      test "carries a type the definition writes without sub types" do
        write_ship(entries: '<SItemPortLoadoutEntryParams itemPortName="hardpoint_cargo_module" entityClassName="TEST_Module" />')

        assert_equal ["Module"], ports.fetch("hardpoint_cargo_module")["types"]
      end

      test "carries tags the definition spells with a capital" do
        write_ship(entries: '<SItemPortLoadoutEntryParams itemPortName="hardpoint_cargo_module" entityClassName="TEST_Module" />')

        port = ports.fetch("hardpoint_cargo_module")

        assert_equal ["TEST_Bomber_Module"], port["port_tags"]
        assert_equal ["TEST_Bomber_Module"], port["required_tags"]
      end

      test "still appends a module port the default loadout leaves empty" do
        port = ports.fetch("hardpoint_front_module")

        assert_nil port["key"]
        assert_equal "3", port["max_size"]
        assert_equal ["Module"], port["types"]
      end

      # The Idris-P's nose port is empty by default, and takes a laser beam or a
      # torpedo launcher all the same.
      test "appends an editable weapon port the default loadout leaves empty" do
        port = ports.fetch("hardpoint_nose_railgun")

        assert_nil port["key"]
        assert_equal "10", port["max_size"]
        assert_equal ["WeaponGun", "MissileLauncher"], port["types"]
      end

      test "leaves out an empty port the game locks, one without a size, or one for no weapon" do
        assert_not ports.key?("hardpoint_spare_gun")
        assert_not ports.key?("hardpoint_sizeless_gun")
        assert_not ports.key?("hardpoint_spare_seat")
      end

      # The seven collector ships name themselves through a key the export
      # declares with a ",P" marker, so `translate` missed and every one of them
      # loaded nameless.
      test "carries a name the export declares with a plural marker" do
        @parser.translations = {"vehicle_NameTEST_Bomber,P" => "Aegis Sabre Firebird Wikelo War Special"}

        assert_equal "Aegis Sabre Firebird Wikelo War Special", parsed_ship["name"]
      end

      test "carries a name the export declares in another case" do
        @parser.translations = {"vehicle_nametest_bomber" => "Drake Pitbull"}

        assert_equal "Drake Pitbull", parsed_ship["name"]
      end

      # A record may write its finished name where a key belongs. The index
      # cannot answer one, so the literal has to keep reaching the record the
      # way it did through `translate`.
      test "carries a name the record writes out rather than names as a key" do
        write_ship(name: "Mission Prospector")

        @parser.translations = {}

        assert_equal "Mission Prospector", parsed_ship["name"]
      end

      # Only the name. Career and role resolve exactly for every key 4.10.1
      # declares, and a description read through the index would arrive with its
      # newlines already unescaped.
      test "leaves the description as the export writes it" do
        @parser.translations = {"vehicle_DescTEST_Bomber" => 'Focus: Combat\n\nA bomber.'}

        assert_equal 'Focus: Combat\n\nA bomber.', parsed_ship["description"]
      end

      test "carries the share of its health at which a hull part detaches" do
        parts = parsed_ship["hull_parts"].index_by { |part| part["name"] }

        assert_in_delta 1.0, parts.fetch("body")["detach_ratio"]
        assert_in_delta 0.0, parts.fetch("hardpoint_wing")["detach_ratio"]
        assert_not parts.fetch("nose").key?("detach_ratio")
      end

      test "carries what a penetrating shot does to fuses and components" do
        write_ship(params: 'fusePenetrationDamageMultiplier="0.7" componentPenetrationDamageMultiplier="0"')

        assert_equal({"fuse" => 0.7, "component" => 0.0}, parsed_ship["penetration_multipliers"])
      end

      test "carries no penetration multipliers for a ship that states none" do
        assert_nil parsed_ship["penetration_multipliers"]
      end

      test "carries the ship's own item size" do
        assert_equal "5", parsed_ship["size"]
      end

      test "carries the furniture its rooms hold" do
        FileUtils.mkdir_p("#{@raw_path}/derived")
        File.write("#{@raw_path}/#{::ScData::Parser::ShipInteriors::ROOMS_FILE}", JSON.generate({
          vehicles: {"TEST_Bomber" => {rooms: [{classes: {"Bed_Single_Test" => 2, "Locker_Test" => 1}}]}}
        }))

        assert_equal({"beds" => 2, "lockers" => 1}, parsed_ship["interior"])
      end

      test "carries no interior for a ship whose rooms are unknown" do
        assert_nil parsed_ship["interior"]
      end

      # The XML states no speed the game honours on a wheeled vehicle, so the
      # exporter derives one from the tyre and engine and the parser reads it.
      test "counts every seat that ejects, the second under the pilot's canopy too" do
        write_seat("TEST_Seat_Pilot", ref: "00000000-0000-0000-0000-0000000005ea", ejects: true)
        write_seat("TEST_Seat_Gunner", ejects: true)
        write_seat("TEST_Seat_Engineer", ejects: false)
        write_ship(ports: canopy_port, entries: <<~XML)
          <SItemPortLoadoutEntryParams itemPortName="hardpoint_seat_pilot" entityClassReference="00000000-0000-0000-0000-0000000005ea" />
          <SItemPortLoadoutEntryParams itemPortName="hardpoint_seat_gunner" entityClassName="Test_Seat_Gunner" />
          <SItemPortLoadoutEntryParams itemPortName="hardpoint_seat_engineer" entityClassName="TEST_Seat_Engineer" />
        XML

        assert_equal 2, parsed_ship["ejection_seats"]
      end

      test "counts no seat that ejects in a ship without a canopy to blow" do
        write_seat("TEST_Seat_Pilot", ejects: true)
        write_ship(entries: '<SItemPortLoadoutEntryParams itemPortName="hardpoint_seat_pilot" entityClassName="TEST_Seat_Pilot" />')

        assert_nil parsed_ship["ejection_seats"]
      end

      test "counts no seat under a canopy that blows while the seat stays put" do
        write_seat("TEST_Seat_Pilot", ejects: false)
        write_ship(ports: canopy_port, entries: '<SItemPortLoadoutEntryParams itemPortName="hardpoint_seat_pilot" entityClassName="TEST_Seat_Pilot" />')

        assert_nil parsed_ship["ejection_seats"]
      end

      test "carries a ground vehicle's speed from the exporter's derived file" do
        write_ground_vehicle
        write_ground_vehicle_speeds({entity: "test_rover", maxSpeed: 35.96, reverseSpeed: nil, acceleration: nil, deceleration: nil})

        assert_equal({"max" => 35.96}, parsed_vehicle["speeds"])
      end

      test "carries reverse and acceleration where the derived file has them" do
        write_ground_vehicle
        write_ground_vehicle_speeds({entity: "test_rover", maxSpeed: 32.0, reverseSpeed: 7.0, acceleration: 8.0, deceleration: 8.0})

        expected = {"max" => 32.0, "reverse" => 7.0, "acceleration" => 8.0, "decceleration" => 8.0}

        assert_equal expected, parsed_vehicle["speeds"]
      end

      test "carries no speeds for a ground vehicle the export has no derived file for" do
        write_ground_vehicle

        assert_empty parsed_vehicle["speeds"]
      end

      test "carries the services the ship provides to a ship landed on it" do
        write_area_services
        write_ship(components: services_provider)

        assert_equal %w[repair rearm quantum_refuel hydrogen_refuel], parsed_ship["landing_services"]
      end

      test "leaves out repair where the ship turns it off" do
        write_area_services
        write_ship(components: services_provider(repair_available: "0"))

        assert_equal %w[rearm quantum_refuel hydrogen_refuel], parsed_ship["landing_services"]
      end

      test "carries no services for a ship that provides none" do
        write_area_services

        assert_equal [], parsed_ship["landing_services"]
      end

      test "writes each service's icon once, beside the models" do
        write_area_services
        write_ship(components: services_provider)
        icons = "#{@raw_path}/Data/UI/Textures/Vector/General/CommonIcons"
        FileUtils.mkdir_p(icons)
        File.write("#{icons}/icon_services_general.svg", "<svg/>")
        File.write("#{icons}/icon_services_rearm.svg", "<svg/>")

        parsed_ship

        assert_equal(
          {
            "repair" => "ui/textures/vector/general/commonicons/icon_services_general.svg",
            "rearm" => "ui/textures/vector/general/commonicons/icon_services_rearm.svg"
          },
          JSON.parse(File.read("#{@base_folder}/parsed/test/landing_services.json"))
        )
        assert_includes Dir.glob("#{@base_folder}/parsed/test/icons/**/*.svg"),
          "#{@base_folder}/parsed/test/icons/ui/textures/vector/general/commonicons/icon_services_rearm.svg"
      end

      # The areas sit in a container the listed one nests, which is where the
      # Idris keeps its hangar's.
      test "carries the areas its containers mark for servicing a landed ship" do
        write_area_services
        write_containers({
          "objectcontainers/ships/test/bomber/body.socpak" => {"children" => ["objectcontainers/ships/test/bomber/bay.socpak"]},
          "objectcontainers/ships/test/bomber/bay.socpak" => {
            "servicingAreas" => [{
              "name" => "GenericShape-ServicesArea",
              "position" => [0.0, -6.5, -0.75],
              "rotation" => [1.0, 0.0, 0.0, 0.0],
              "shapes" => [{"type" => "Box", "boxMin" => [-7.5, -22.5, -3.0], "boxMax" => [7.5, 22.5, 3.0]}]
            }]
          }
        }, derivation: true)
        write_ship(components: services_provider, object_containers: <<~'XML')
          <SVehicleObjectContainerParams fileName="ObjectContainers\Ships\TEST\bomber\body.socpak" boneName="animated_body">
            <Offset>
              <Rotation x="0" y="0" z="90" />
              <Position x="1" y="2" z="3" />
            </Offset>
          </SVehicleObjectContainerParams>
        XML

        assert_equal(
          [{
            "name" => "GenericShape-ServicesArea",
            "container" => "objectcontainers/ships/test/bomber/bay.socpak",
            "root_container" => "objectcontainers/ships/test/bomber/body.socpak",
            "bone" => "animated_body",
            "offset" => {"position" => [1.0, 2.0, 3.0], "rotation" => [0.0, 0.0, 90.0]},
            "position" => [0.0, -6.5, -0.75],
            "rotation" => [1.0, 0.0, 0.0, 0.0],
            "shapes" => [{"type" => "Box", "boxMin" => [-7.5, -22.5, -3.0], "boxMax" => [7.5, 22.5, 3.0]}]
          }],
          parsed_ship["servicing_areas"]
        )
      end

      test "provides no services where zone servicing has no area to service in" do
        write_area_services
        write_containers({"objectcontainers/ships/test/bomber/body.socpak" => {}}, derivation: true)
        write_ship(components: services_provider, object_containers: '<SVehicleObjectContainerParams fileName="objectcontainers/ships/test/bomber/body.socpak" />')

        assert_equal [], parsed_ship["landing_services"]
      end

      test "keeps the services of an export that does not collect servicing areas" do
        write_area_services
        write_containers({"objectcontainers/ships/test/bomber/body.socpak" => {}})
        write_ship(components: services_provider, object_containers: '<SVehicleObjectContainerParams fileName="objectcontainers/ships/test/bomber/body.socpak" />')

        assert_equal %w[repair rearm quantum_refuel hydrogen_refuel], parsed_ship["landing_services"]
      end

      test "carries no servicing areas for a ship whose containers mark none" do
        write_containers({"objectcontainers/ships/test/bomber/body.socpak" => {}})
        write_ship(object_containers: '<SVehicleObjectContainerParams fileName="objectcontainers/ships/test/bomber/body.socpak" />')

        assert_nil parsed_ship["servicing_areas"]
      end

      private def write_containers(containers, derivation: false)
        file = {containers:}
        file[:derivation] = {servicingAreas: "areas tagged ShipServicingArea"} if derivation

        FileUtils.mkdir_p("#{@raw_path}/derived")
        File.write("#{@raw_path}/#{::ScData::Parser::ServicingAreas::CONTAINERS_FILE}", JSON.generate(file))
      end

      private def services_provider(repair_available: "1")
        <<~XML
          <ShipServicesProviderParams repairAvailable="#{repair_available}" useZoneServicing="1" allowHostile="0" usingRequireBeingLanded="1" servicesClass="00000000-0000-0000-0000-0000000a5e00" />
        XML
      end

      private def write_area_services
        FileUtils.mkdir_p("#{@raw_path}/#{::ScData::Parser::BaseParser::FOUNDRY_PATH}/areaservices")

        File.write("#{@raw_path}/#{::ScData::Parser::BaseParser::FOUNDRY_PATH}/areaservices/test_vehicleservices.xml", <<~XML)
          <AreaServices.TEST_VehicleServices __ref="00000000-0000-0000-0000-0000000a5e00">
            <service>
              <RepairShipServiceDef icon="UI/Textures/Vector/General/CommonIcons/icon_services_general.svg" repairCommodity="00000000-0000-0000-0000-000000000001" />
              <RestockShipServiceDef icon="UI/Textures/Vector/General/CommonIcons/icon_services_rearm.svg" AmmoCommodity="00000000-0000-0000-0000-000000000002" />
              <RefuelShipServiceDefQuantum fuelCommodity="00000000-0000-0000-0000-000000000003" />
              <RefuelShipServiceDefHydrogen fuelCommodity="00000000-0000-0000-0000-000000000004" />
            </service>
          </AreaServices.TEST_VehicleServices>
        XML
      end

      # An AI-only Vanduul hull in 4.10.3 names an implementation file the
      # export does not ship.
      test "still parses a ship whose implementation file is missing" do
        FileUtils.rm("#{@raw_path}/Data/#{DEFINITION_PATH}")

        ship = parsed_ship

        assert_nil ship["mass"]
        assert_nil ship["hull_health"]
      end

      test "adds up the mass of every part" do
        write_variant_definition

        assert_in_delta 1_500.5, parsed_ship["mass"]
      end

      test "carries no mass for a definition whose parts state none" do
        assert_nil parsed_ship["mass"]
      end

      test "sets a variant's own values on the parts its modification names" do
        write_ship(params: %(modification="Heavy"))
        write_variant_definition

        ship = parsed_ship

        assert_in_delta 2_700.0, ship["hull_health"]
        assert_in_delta 1_700.5, ship["mass"]
      end

      test "carries the port size a variant sets, whatever case it spells it in" do
        write_ship(params: %(modification="Heavy"), entries: '<SItemPortLoadoutEntryParams itemPortName="hardpoint_gun" entityClassName="TEST_Gun" />')
        write_variant_definition

        port = ports.fetch("hardpoint_gun")

        assert_equal ["3", "3"], port.values_at("min_size", "max_size")
      end

      test "reads a variant's parts from its patch file, with the modification's values on top" do
        write_ship(params: %(modification="Racer"))
        write_variant_definition
        write_patch(<<~XML)
          <Parts id="xmlParts">
            <Part name="TEST_Racer" class="Animated" mass="900" id="modName">
              <Parts>
                <Part name="nose" class="AnimatedJoint" damageMax="100" id="modNose" />
              </Parts>
            </Part>
          </Parts>
        XML

        ship = parsed_ship

        assert_equal ["TEST_Racer", "nose"], ship["hull_parts"].pluck("name")
        assert_in_delta 100.0, ship["hull_health"]
        assert_in_delta 800.0, ship["mass"]
      end

      test "reads a variant as its base ship where the export does not ship its patch file" do
        write_ship(params: %(modification="Racer"))
        write_variant_definition

        ship = parsed_ship

        assert_in_delta 1_200.0, ship["hull_health"]
        assert_in_delta 1_300.5, ship["mass"]
      end

      private def write_variant_definition
        write_definition_file(DEFINITION_PATH, <<~XML)
          <Vehicle id="modVehicle">
            <Parts id="xmlParts">
              <Part name="TEST_Bomber" class="Animated" mass="1000" id="modName">
                <Parts>
                  <Part name="nose" class="AnimatedJoint" damageMax="1000" id="modNose" />
                  <Part name="wing" class="AnimatedJoint" damageMax="200" mass="500.5" />
                  <Part name="hardpoint_gun" class="ItemPort">
                    <ItemPort minSize="1" maxSize="1" id="modGun" />
                  </Part>
                </Parts>
              </Part>
            </Parts>
            <Modifications>
              <Modification name="Heavy" patchFile="">
                <Elems>
                  <Elem idRef="modName" name="mass" value="1200" />
                  <Elem idRef="modNose" name="damageMax" value="2500" />
                  <Elem idRef="modGun" name="minsize" value="3" />
                  <Elem idRef="modGun" name="maxsize" value="3" />
                  <Elem idRef="modGone" name="damageMax" value="9999" />
                </Elems>
              </Modification>
              <Modification name="Racer" patchFile="Modifications/TEST_Racer">
                <Elems>
                  <Elem idRef="modName" name="mass" value="800" />
                </Elems>
              </Modification>
            </Modifications>
          </Vehicle>
        XML
      end

      private def write_patch(parts)
        write_definition_file("#{File.dirname(DEFINITION_PATH)}/Modifications/TEST_Racer.xml", "<Modifications>#{parts}</Modifications>")
      end

      private def write_definition_file(path, xml)
        FileUtils.mkdir_p("#{@raw_path}/Data/#{File.dirname(path)}")
        File.write("#{@raw_path}/Data/#{path}", xml)
      end

      # A snub craft docks through the same vehicle attach port; only the
      # command module's port is tagged as one.
      test "carries the command module a ship docks" do
        write_docking_ship(port_tag: "Dock_Command_Module")

        assert_equal "TEST_Command_Module", parsed_ship["command_module"]
      end

      test "carries no command module for a docked snub craft" do
        write_docking_ship(port_tag: "Dock_Merlin")

        assert_nil parsed_ship["command_module"]
      end

      private def write_docking_ship(port_tag:)
        File.write("#{@raw_path}/#{::ScData::Parser::BaseParser::FOUNDRY_PATH}/entities/spaceships/test_command_module.xml", <<~XML)
          <EntityClassDefinition.TEST_Command_Module __ref="00000000-0000-0000-0000-0000000c0de0">
            <Components>
              <VehicleComponentParams vehicleName="@vehicle_NameTEST_Command_Module" />
            </Components>
          </EntityClassDefinition.TEST_Command_Module>
        XML

        write_ship(
          ports: <<~XML,
            <SItemPortDef Name="hardpoint_docking_module" MinSize="1" MaxSize="1" PortTags="#{port_tag}" Flags="uneditable" />
          XML
          entries: <<~XML
            <SItemPortLoadoutEntryParams itemPortName="hardpoint_docking_module" entityClassReference="00000000-0000-0000-0000-00000000d0c0">
              <loadout>
                <SItemPortLoadoutManualParams>
                  <entries>
                    <SItemPortLoadoutEntryParams itemPortName="itemport_vehicle_attach" entityClassReference="00000000-0000-0000-0000-0000000c0de0" />
                  </entries>
                </SItemPortLoadoutManualParams>
              </loadout>
            </SItemPortLoadoutEntryParams>
          XML
        )
      end

      private def canopy_port
        '<SItemPortDef Name="hardpoint_seat_pilot" MinSize="1" MaxSize="1" Flags="$uneditable EjectCanopy" />'
      end

      private def write_seat(name, ejects:, ref: SecureRandom.uuid)
        folder = "#{@raw_path}/#{::ScData::Parser::BaseParser::FOUNDRY_PATH}/entities/scitem/ships/seat"
        FileUtils.mkdir_p(folder)

        File.write("#{folder}/#{name.downcase}.xml", <<~XML)
          <EntityClassDefinition.#{name} __ref="#{ref}">
            <Components>
              <SCItemSeatParams>
                <ejection>#{'<SCItemSeatEjectParams ejectionLoopTime="1" />' if ejects}</ejection>
              </SCItemSeatParams>
            </Components>
          </EntityClassDefinition.#{name}>
        XML
      end

      private def parsed_vehicle
        @parser.all

        JSON.parse(File.read("#{@base_folder}/parsed/test/models/test_rover.json"))
      end

      private def write_ground_vehicle
        FileUtils.mkdir_p("#{@raw_path}/#{::ScData::Parser::BaseParser::FOUNDRY_PATH}/entities/groundvehicles")

        File.write("#{@raw_path}/#{::ScData::Parser::BaseParser::FOUNDRY_PATH}/entities/groundvehicles/test_rover.xml", <<~XML)
          <EntityClassDefinition.TEST_Rover __ref="00000000-0000-0000-0000-00000000c0c0">
            <Components>
              <VehicleComponentParams vehicleName="@vehicle_NameTEST_Rover" vehicleDefinition="#{DEFINITION_PATH}" />
            </Components>
            <StaticEntityClassData>
              <SEntityInsuranceProperties>
                <shipInsuranceParams baseWaitTimeMinutes="1" mandatoryWaitTimeMinutes="1" baseExpeditingFee="100" />
              </SEntityInsuranceProperties>
            </StaticEntityClassData>
          </EntityClassDefinition.TEST_Rover>
        XML
      end

      private def write_ground_vehicle_speeds(*vehicles)
        FileUtils.mkdir_p("#{@raw_path}/derived")
        File.write("#{@raw_path}/#{::ScData::Parser::ModelsParser::GROUND_VEHICLES_FILE}", JSON.generate({vehicles:}))
      end

      private def parsed_ship
        @parser.all

        JSON.parse(File.read("#{@base_folder}/parsed/test/models/test_bomber.json"))
      end

      private def write_ship(name: "@vehicle_NameTEST_Bomber", ports: "", entries: "", components: "", object_containers: "", params: "")
        FileUtils.mkdir_p("#{@raw_path}/#{::ScData::Parser::BaseParser::FOUNDRY_PATH}/entities/spaceships")

        File.write("#{@raw_path}/#{::ScData::Parser::BaseParser::FOUNDRY_PATH}/entities/spaceships/test_bomber.xml", <<~XML)
          <EntityClassDefinition.TEST_Bomber __ref="00000000-0000-0000-0000-00000000b0b0">
            <Components>
              <VehicleComponentParams vehicleName="#{name}" vehicleDescription="@vehicle_DescTEST_Bomber" vehicleDefinition="#{DEFINITION_PATH}" #{params}>
                <objectContainers>#{object_containers}</objectContainers>
              </VehicleComponentParams>
              <SAttachableComponentParams>
                <AttachDef Type="NOITEM_Vehicle" SubType="Vehicle_Spaceship" Size="5" />
              </SAttachableComponentParams>
              #{components}
              <SItemPortContainerComponentParams>
                <Ports>
                  <SItemPortDef Name="hardpoint_relay" MinSize="0" MaxSize="1" PortTags="Relay_Bay" RequiredPortTags="$Relay_Bay" Flags="$uneditable">
                    <Types>
                      <SItemPortDefTypes Type="Relay" />
                    </Types>
                  </SItemPortDef>
                  <SItemPortDef Name="hardpoint_weapon" MinSize="1" MaxSize="1">
                    <Types>
                      <SItemPortDefTypes Type="WeaponGun">
                        <SubTypes>
                          <Enum value="Gun" />
                        </SubTypes>
                      </SItemPortDefTypes>
                    </Types>
                  </SItemPortDef>
                  <SItemPortDef Name="hardpoint_front_module" MinSize="3" MaxSize="3">
                    <Types>
                      <SItemPortDefTypes Type="Module" />
                    </Types>
                  </SItemPortDef>
                  #{ports}
                </Ports>
              </SItemPortContainerComponentParams>
              <SEntityComponentDefaultLoadoutParams>
                <loadout>
                  <SItemPortLoadoutManualParams>
                    <entries>
                      <SItemPortLoadoutEntryParams itemPortName="hardpoint_torpedorack" entityClassName="TEST_Torpedo_Rack" />
                      <SItemPortLoadoutEntryParams itemPortName="hardpoint_relay" entityClassName="TEST_Relay" />
                      <SItemPortLoadoutEntryParams itemPortName="hardpoint_weapon" entityClassName="TEST_Gun" />
                      #{entries}
                    </entries>
                  </SItemPortLoadoutManualParams>
                </loadout>
              </SEntityComponentDefaultLoadoutParams>
            </Components>
          </EntityClassDefinition.TEST_Bomber>
        XML
      end

      # The ports sit one level down in the part tree, which is where a real
      # ship keeps them.
      private def write_definition
        FileUtils.mkdir_p("#{@raw_path}/Data/#{File.dirname(DEFINITION_PATH)}")

        File.write("#{@raw_path}/Data/#{DEFINITION_PATH}", <<~XML)
          <Vehicle>
            <Parts>
              <Part name="body" class="Animated" damageMax="1000" detachRatio="1">
                <Parts>
                  <Part name="hardpoint_torpedorack" class="ItemPort">
                    <ItemPort minSize="3" maxSize="10" flags="editable $swaponly" portTags="Eclipse_BombRack" requiredTags="$Eclipse_BombRack">
                      <Types>
                        <Type type="MissileLauncher" subtypes="MissileRack" />
                        <Type type="BombLauncher" subtypes="BombRack" />
                      </Types>
                    </ItemPort>
                  </Part>
                  <Part name="hardpoint_nose_railgun" class="ItemPort">
                    <ItemPort minSize="10" maxSize="10" flags="editable">
                      <Types>
                        <Type type="WeaponGun" subtypes="Gun" />
                        <Type type="MissileLauncher" subtypes="Torpedo" />
                      </Types>
                    </ItemPort>
                  </Part>
                  <Part name="hardpoint_spare_gun" class="ItemPort">
                    <ItemPort minSize="3" maxSize="3" flags="uneditable">
                      <Types>
                        <Type type="WeaponGun" subtypes="Gun" />
                      </Types>
                    </ItemPort>
                  </Part>
                  <Part name="hardpoint_sizeless_gun" class="ItemPort">
                    <ItemPort flags="editable">
                      <Types>
                        <Type type="WeaponGun" subtypes="Gun" />
                      </Types>
                    </ItemPort>
                  </Part>
                  <Part name="hardpoint_spare_seat" class="ItemPort">
                    <ItemPort minSize="1" maxSize="1" flags="editable">
                      <Types>
                        <Type type="Seat" subtypes="Pilot" />
                      </Types>
                    </ItemPort>
                  </Part>
                  <Part name="hardpoint_cargo_module" class="ItemPort">
                    <ItemPort minSize="3" maxSize="3" flags="swaponly editable" PortTags="TEST_Bomber_Module" RequiredTags="$TEST_Bomber_Module">
                      <Types>
                        <Type type="Module" />
                      </Types>
                    </ItemPort>
                  </Part>
                  <Part name="hardpoint_wing" class="Animated" damageMax="500" detachRatio="0" />
                  <Part name="nose" class="Animated" damageMax="200" />
                </Parts>
              </Part>
            </Parts>
          </Vehicle>
        XML
      end
    end
  end
end
