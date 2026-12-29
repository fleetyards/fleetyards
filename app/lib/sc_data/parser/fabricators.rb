module ScData
  module Parser
    # The item fabricators a vehicle may carry, and what each one crafts faster.
    #
    # They are filed as base building furniture rather than as ship items, and a
    # ship's loadout names one by its ref. The port they sit on is not a sign of
    # one: most ships call it `hardpoint_fabricator`, the Auxilia
    # `hardpoint_crafter`.
    class Fabricators
      PATH = "entities/basebuilding/interactables"

      # The export names the blueprint categories nowhere, only their refs. What
      # each holds is read off the blueprints filed under it: all personal armor
      # in the one, personal weapons, their attachments and ammo in the other.
      BONUS_CATEGORIES = {
        "35b0267e-cce0-46cc-a3ec-250271fe2ef3" => "armor",
        "f9ccf95d-ad0e-4c33-97e0-e56c847a7e37" => "weapons"
      }.freeze

      def initialize(import_path:)
        @import_path = import_path
      end

      # The fabricator among a vehicle's ports, its name still the export's
      # translation key.
      def for(loadout)
        loadout.each do |entry|
          fabricator = index[entry[:ref]] || index[entry[:key]&.downcase]
          return fabricator if fabricator
        end

        nil
      end

      private def index
        @index ||= Dir.glob("#{@import_path}/#{PATH}/**/*.xml").each_with_object({}) do |file, fabricators|
          xml = File.read(file)
          next unless xml.include?("<CrafterComponentParams")

          key, values = Hash.from_xml(xml).first
          fabricator = {name: name(values), bonus: bonus(values.dig("Components", "CrafterComponentParams"))}.compact

          fabricators[key.split(".").last.downcase] = fabricator
          fabricators[values["__ref"]] = fabricator if values["__ref"].present?
        end
      end

      private def name(values)
        values.dig("Components", "SAttachableComponentParams", "AttachDef", "Localization", "Name").presence
      end

      # Left out for a category we cannot name: a figure that does not say what
      # it speeds up would read as if it sped up everything.
      private def bonus(crafter)
        modifiers = crafter["modifiers"]
        return unless modifiers.is_a?(Hash)

        Array.wrap(modifiers["CraftingModifierParams"]).each do |modifier|
          multiplier = modifier.dig("modifierType", "CraftingModifierType_Time", "timeMultiplier")&.to_f
          category = category(modifier)

          return {category:, time_multiplier: multiplier} if multiplier && category
        end

        nil
      end

      private def category(modifier)
        refs = modifier.dig("modifierCondition", "CraftingModifierCondition_BlueprintCategory", "categories", "Reference")

        Array.wrap(refs).filter_map { |ref| BONUS_CATEGORIES[ref["value"]] }.first
      end
    end
  end
end
