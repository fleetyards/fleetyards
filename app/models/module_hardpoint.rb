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

  # A module slot as a build has it: its port's name, and the part it comes
  # with.
  Slot = Data.define(:sc_name, :component)

  # The module slots a build's game files give a hull, and the module each
  # comes with. A slot only one build makes a module slot -- a port live leaves
  # empty -- reads as that build has it. By default the build served, which
  # while a newer one is still loading is not the configured one
  # `Hardpoint#facts` reads.
  def self.game_file_slots(model, source = ::ScData::Source.current.served_for(::HardpointBuild))
    ports = model.hardpoints.game_files.in_build(source)
    module_in_build = ::HardpointBuild.where(environment: source.environment, version: source.version, category: :module)

    # Narrowed in SQL to what either the build or the row calls a module slot;
    # which of the two answers is picked below.
    ports.where(category: :module).or(ports.where(id: module_in_build.select(:hardpoint_id)))
      .includes(:component, builds: :component)
      .filter_map do |hp|
        facts = hp.builds.find { |build| build.environment == source.environment && build.version == source.version } || hp
        Slot.new(sc_name: hp.sc_name, component: facts.component) if facts.category == "module"
      end
  end

  def self.stock_key(slot)
    slot.component&.sc_key&.downcase
  end

  # A module's slot is shared by every source, so any build that has the slot
  # places it: the one being loaded, and each environment's served build.
  def self.placing_sources(source = nil)
    served = ::ScData::Source.configured.map { |configured| configured.served_for(::HardpointBuild) }

    [source, *served].compact.uniq { |candidate| [candidate.environment, candidate.version] }
  end

  # A module imported before the game files gave its hull a module slot was
  # linked to none, and nothing else ever places it.
  def self.fill_missing_slots(model, source: nil)
    sources = placing_sources(source)

    where(model:, slot: nil).includes(:model_module).find_each do |module_hardpoint|
      slot = derive_slot(model, module_hardpoint.model_module, sources:)
      module_hardpoint.update!(slot:) if slot
    end
  end

  # The build being loaded comes first: a slot an older build of another
  # environment still has may be one this build renamed. A slot found by its
  # stock module or position in any build wins over a hull's only slot.
  def self.derive_slot(model, model_module, sources: placing_sources)
    slots_by_source = sources.map { |source| game_file_slots(model, source) }.reject(&:empty?)
    return nil if slots_by_source.empty?

    mod_key = (model_module.sc_key || "").downcase
    mod_name = (model_module.name || "").downcase

    matched = slots_by_source.lazy.filter_map do |module_slots|
      module_slots.find do |slot|
        name = slot.sc_name || ""

        stock_key(slot) == mod_key ||
          POSITION_KEYWORDS.any? do |kw|
            name.include?(kw) && (mod_key.include?(kw) || mod_name.include?(kw))
          end
      end
    end.first
    return matched.sc_name if matched

    slots_by_source.find(&:one?)&.first&.sc_name
  end
end
