# frozen_string_literal: true

require "test_helper"
require "tmpdir"

module ScData
  module Parser
    class FabricatorsTest < ActiveSupport::TestCase
      ARMOR = "35b0267e-cce0-46cc-a3ec-250271fe2ef3"

      setup do
        @import_path = Dir.mktmpdir
        FileUtils.mkdir_p("#{@import_path}/#{Fabricators::PATH}")
      end

      teardown { FileUtils.remove_entry(@import_path) }

      test "finds the fabricator a port names by ref, whatever the port is called" do
        write_record(modifier(ARMOR))

        assert_equal(
          {name: "@crafting_machine_Test", bonus: {category: "armor", time_multiplier: 0.7}},
          fabricator([{name: "hardpoint_seat", ref: "seat", key: nil}, {name: "hardpoint_crafter", ref: "fab-ref", key: nil}])
        )
      end

      test "finds the fabricator a port names by class" do
        write_record("")

        assert_equal({name: "@crafting_machine_Test"}, fabricator([{name: "port", ref: nil, key: "Test_Fabricator"}]))
      end

      test "leaves out a bonus on a category it cannot name" do
        write_record(modifier("00000000-0000-0000-0000-00000000cafe"))

        assert_equal({name: "@crafting_machine_Test"}, fabricator([{name: "port", ref: "fab-ref", key: nil}]))
      end

      test "is nothing for a ship without one" do
        write_record("")

        assert_nil fabricator([{name: "hardpoint_seat", ref: "seat", key: nil}, {name: "empty", ref: nil, key: nil}])
      end

      private def fabricator(loadout)
        Fabricators.new(import_path: @import_path).for(loadout)
      end

      private def modifier(category)
        <<~XML
          <modifiers>
            <CraftingModifierParams>
              <modifierType><CraftingModifierType_Time timeMultiplier="0.7" /></modifierType>
              <modifierCondition>
                <CraftingModifierCondition_BlueprintCategory>
                  <categories><Reference value="#{category}" /></categories>
                </CraftingModifierCondition_BlueprintCategory>
              </modifierCondition>
            </CraftingModifierParams>
          </modifiers>
        XML
      end

      private def write_record(modifiers)
        File.write("#{@import_path}/#{Fabricators::PATH}/test_fabricator.xml", <<~XML)
          <EntityClassDefinition.Test_Fabricator __ref="fab-ref">
            <Components>
              <CrafterComponentParams baseCraftingTime="1">#{modifiers}</CrafterComponentParams>
              <SAttachableComponentParams>
                <AttachDef Type="Crafter"><Localization Name="@crafting_machine_Test" /></AttachDef>
              </SAttachableComponentParams>
            </Components>
          </EntityClassDefinition.Test_Fabricator>
        XML
      end
    end
  end
end
