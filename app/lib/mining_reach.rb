# frozen_string_literal: true

# What it takes to crack a rock, and what there is to crack.
#
# A rock cracks when the laser's fracture power, bent by the rock's resistance,
# covers its mass:
#
#   P x (1 - r x R) >= mass x decayPerMass
#
# P is the laser's fracture power times every module's power change (they
# multiply), r the rock's resistance off the scanner and R the laser's
# resistance factor, 1 + its modifier, times each module's. The heaviest rock
# a loadout cracks is therefore P x (1 - r x R) / decayPerMass. Checked against
# five cracks in game; it ignores the curve factor, the Easy/Medium/Hard bands
# and lasers stacking on one rock.
#
# A rock's resistance is not in the records and does not follow from its ores',
# so this hands out the parts and the page asks the reader for the resistance.
class MiningReach
  Laser = Data.define(:component, :category, :fracture_power, :resistance_modifier, :module_slots, :models)
  Tool = Data.define(:equipment, :fracture_power, :resistance_modifier)
  Module = Data.define(:component, :activation, :fracture_power, :resistance_modifier)

  # Copies the game keeps for its designers: templates and test rigs.
  NOISE_KEYS = /template|_test/i

  # Size 0 heads sit on ground vehicles (the ROC, the ATLS GEO); the rest on ships.
  VEHICLE_SIZE = "0"

  MINING_LASER_SQL = "type_data -> 'mining' -> 'fracture_power_max' IS NOT NULL"
  MINING_MODULE_SQL = "(type_data ->> 'mining_module')::boolean"
  MINING_TOOL_SQL = "stats -> 'tool_actions' @> '[{\"kind\": \"mining\"}]'"

  def self.lasers
    builds = ComponentBuild.current(Component.served_source).where(MINING_LASER_SQL).where(hidden: false)
    components = mining_components(builds)
    models = mounted_on_models(components.map(&:id))

    lasers = components.map do |component|
      figures = component.type_data["mining"]

      Laser.new(
        component:,
        category: (component.size.to_s == VEHICLE_SIZE) ? "vehicle" : "ship",
        fracture_power: figures["fracture_power_max"].to_f,
        resistance_modifier: figures.dig("modifiers", "resistance")&.to_f,
        module_slots: figures["module_slots"].to_i,
        models: models.fetch(component.id, [])
      )
    end

    # The game names a spare head after the laser it was cloned from -- an
    # unmounted MPUV arm is another "Arbor MH1" -- so a name stands for the one
    # a ship carries.
    lasers.group_by { |laser| laser.component.name }.map do |_name, namesakes|
      namesakes.max_by { |laser| [laser.models.size, -laser.component.sc_key.to_s.length] }
    end
  end

  # Modules that change what cracking takes: power or resistance. The rest
  # tune the charge window or the extraction beam.
  def self.modules
    builds = ComponentBuild.current(Component.served_source).where(MINING_MODULE_SQL).where(hidden: false)

    mining_components(builds).filter_map do |component|
      figures = component.type_data
      power = figures["fracture_power"]&.to_f
      resistance = figures.dig("modifiers", "resistance")&.to_f

      next if power.nil? && resistance.nil?

      Module.new(component:, activation: figures["activation"], fracture_power: power, resistance_modifier: resistance)
    end
  end

  # Hand mining is the multi-tool's head. Its paints fire the same beam, so
  # one tool stands for each beam there is, under the plainest name.
  def self.tools
    builds = EquipmentBuild.current(Equipment.served_source).where(MINING_TOOL_SQL).where(hidden: false)
    equipment = Equipment.where(id: builds.select(:equipment_id)).includes(:build).to_a

    equipment
      .group_by { |item| mining_action(item)&.dig("power").to_f }
      .reject { |power, _items| power.zero? }
      .map do |power, items|
        Tool.new(equipment: items.min_by { |item| [item.sc_key.to_s.length, item.sc_key.to_s] }, fracture_power: power, resistance_modifier: nil)
      end
  end

  def self.deposits
    DepositBuild.current(Deposit.served_source)
      .includes(deposit_ores: :ore)
      .sort_by { |build| [DepositBuild::CATEGORIES.index(build.category), build.name.to_s.downcase, build.setting.to_s] }
  end

  private_class_method def self.mining_components(builds)
    Component.where(id: builds.select(:component_id))
      .where("components.sc_key IS NULL OR components.sc_key !~* ?", NOISE_KEYS.source)
      .includes(:build, :manufacturer)
      .select { |component| component.name.present? }
      .sort_by { |component| [component.size.to_s, component.name.downcase] }
  end

  private_class_method def self.mining_action(item)
    Array.wrap(item.stats&.dig("tool_actions")).find { |action| action["kind"] == "mining" }
  end

  # { laser id => [Model] }, for the slots of the served build that hold one.
  private_class_method def self.mounted_on_models(laser_ids)
    return {} if laser_ids.empty?

    source = ::ScData::Source.current.served_for(HardpointBuild)
    slot_lasers = HardpointBuild.current(source).where(component_id: laser_ids).pluck(:hardpoint_id, :component_id)
    slot_lasers += Hardpoint.in_build(source)
      .where(component_id: laser_ids)
      .where.not(id: HardpointBuild.current(source).select(:hardpoint_id))
      .pluck(:id, :component_id)

    roots = roots_of(slot_lasers.map(&:first))
    models = Model.visible.active.where(id: roots.values.uniq).index_by(&:id)

    slot_lasers.each_with_object(Hash.new { |hash, key| hash[key] = [] }) do |(slot_id, laser_id), index|
      model = models[roots[slot_id]]
      index[laser_id] |= [model] if model
    end.transform_values { |list| list.sort_by(&:name) }
  end

  # { slot id => model id }, one query per level of nesting rather than per slot.
  private_class_method def self.roots_of(slot_ids)
    pending = slot_ids.to_h { |id| [id, id] }
    roots = {}

    until pending.empty?
      parents = Hardpoint.where(id: pending.values.uniq).pluck(:id, :parent_type, :parent_id).to_h { |id, type, parent_id| [id, [type, parent_id]] }

      pending = pending.each_with_object({}) do |(slot_id, node_id), next_level|
        type, parent_id = parents[node_id]
        case type
        when "Hardpoint" then next_level[slot_id] = parent_id
        when "Model" then roots[slot_id] = parent_id
        end
      end
    end

    roots
  end
end
