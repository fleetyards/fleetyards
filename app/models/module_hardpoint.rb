# frozen_string_literal: true

class ModuleHardpoint < ApplicationRecord
  belongs_to :model, touch: true, counter_cache: true
  # Linking, unlinking or editing a slot changes what the module embeds, and
  # its cached fragments are keyed on the module.
  belongs_to :model_module, touch: true

  POSITION_KEYWORDS = %w[front rear bow stern left right].freeze

  def self.ransackable_attributes(auth_object = nil)
    ["model_id", "model_module_id", "slot", "created_at", "updated_at"]
  end

  # The module each slot comes with from the factory, by slot: the build's game
  # files name it as the slot's stock component. Every vehicle of the model can
  # fit these without owning them.
  def self.stock_modules(model)
    stock_keys = game_file_slots(model)
      .each_with_object({}) do |hp, keys|
        key = stock_key(hp)
        keys[hp.sc_name] = key if key.present?
      end
    return {} if stock_keys.empty?

    where(model:, slot: stock_keys.keys).includes(:model_module)
      .each_with_object({}) do |module_hardpoint, stock|
        next unless module_hardpoint.model_module.sc_key&.downcase == stock_keys[module_hardpoint.slot]

        stock[module_hardpoint.slot] = module_hardpoint.model_module_id
      end
  end

  # A module slot as the build shown has it: its port's name, and the part it
  # comes with.
  Slot = Data.define(:sc_name, :component)

  # The module slots the build's game files give a hull, and the module each
  # comes with, which `stock_modules` and `derive_slot` both read. A slot only
  # one build makes a module slot -- a port live leaves empty -- reads as that
  # build has it. The build is the one served, which while a newer one is still
  # loading is not the configured one `Hardpoint#facts` reads.
  def self.game_file_slots(model)
    source = ::ScData::Source.current.served_for(::HardpointBuild)

    model.hardpoints.game_files.in_build(source)
      .includes(:component, builds: :component)
      .filter_map do |hp|
        facts = hp.builds.find { |build| build.environment == source.environment && build.version == source.version } || hp
        Slot.new(sc_name: hp.sc_name, component: facts.component) if facts.category == "module"
      end
  end

  def self.stock_key(slot)
    slot.component&.sc_key&.downcase
  end

  # A module imported before the game files gave its hull a module slot was
  # linked to none, and nothing else ever places it.
  def self.fill_missing_slots(model)
    where(model:, slot: nil).includes(:model_module).find_each do |module_hardpoint|
      slot = derive_slot(model, module_hardpoint.model_module)
      module_hardpoint.update!(slot:) if slot
    end
  end

  def self.derive_slot(model, model_module)
    module_slots = game_file_slots(model)
    return nil if module_slots.empty?

    mod_key = (model_module.sc_key || "").downcase
    mod_name = (model_module.name || "").downcase

    slot = module_slots.find do |hp|
      hp_name = hp.sc_name || ""

      stock_key(hp) == mod_key ||
        POSITION_KEYWORDS.any? do |kw|
          hp_name.include?(kw) && (mod_key.include?(kw) || mod_name.include?(kw))
        end
    end

    slot ||= module_slots.first if module_slots.count == 1

    slot&.sc_name
  end
end
