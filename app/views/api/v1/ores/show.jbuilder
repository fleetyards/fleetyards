# frozen_string_literal: true

json.partial! "api/v1/ores/ore", ore: @ore, categories: @categories.fetch(@ore.id, [])
json.optimal_window_midpoint @ore.optimal_window_midpoint&.to_f
json.optimal_window_randomness @ore.optimal_window_randomness&.to_f
json.optimal_window_thinness @ore.optimal_window_thinness&.to_f
json.explosion_multiplier @ore.explosion_multiplier&.to_f
json.cluster_factor @ore.cluster_factor&.to_f
json.density @ore.density&.to_f

json.deposits @deposit_ores do |deposit_ore|
  build = deposit_ore.deposit_build

  json.name build.name
  json.category build.category
  json.setting build.setting
  json.min_percentage deposit_ore.min_percentage.to_f
  json.max_percentage deposit_ore.max_percentage.to_f
  json.partial!("api/v1/ores/size", build:)

  # A field with neither a page nor a name in the game's text is one no
  # reader could find, so it is left out rather than shown by its file key.
  spawns = build.spawns.select { |spawn| spawn.location || spawn.name.present? }

  json.spawns spawns do |spawn|
    json.name spawn.location&.name || spawn.name
    if spawn.location
      json.location do
        json.partial! "api/v1/locations/link", location: spawn.location
      end
    else
      json.location nil
    end
    json.share spawn.share.to_f
  end
end
