# frozen_string_literal: true

json.lasers @lasers do |laser|
  json.slug laser.component.slug
  json.name laser.component.name
  json.size laser.component.size.to_s
  json.manufacturer laser.component.manufacturer&.name
  json.category laser.category
  json.fracture_power laser.fracture_power
  json.resistance_modifier laser.resistance_modifier
  json.module_slots laser.module_slots
  json.models laser.models do |model|
    json.slug model.slug
    json.name model.name
  end
end

json.modules @modules do |mining_module|
  json.slug mining_module.component.slug
  json.name mining_module.component.name
  json.activation mining_module.activation
  json.fracture_power mining_module.fracture_power
  json.resistance_modifier mining_module.resistance_modifier
end

json.tools @tools do |tool|
  json.slug tool.equipment.slug
  json.name tool.equipment.name
  json.fracture_power tool.fracture_power
  json.resistance_modifier tool.resistance_modifier
end

json.rocks @rocks do |build|
  json.name build.name
  json.category build.category
  json.setting build.setting
  json.partial!("api/v1/ores/size", build:)
  json.decay_per_mass build.decay_per_mass&.to_f
  json.ores build.deposit_ores do |deposit_ore|
    json.slug deposit_ore.ore.slug
    json.name deposit_ore.ore.name
  end
end
