# frozen_string_literal: true

json.array! @deposits do |build|
  json.name build.name
  json.category build.category
  json.setting build.setting
  json.share build.share.to_f
  json.partial!("api/v1/ores/size", build:)
  json.ores build.deposit_ores do |deposit_ore|
    json.slug deposit_ore.ore.slug
    json.name deposit_ore.ore.name
    json.min_percentage deposit_ore.min_percentage.to_f
    json.max_percentage deposit_ore.max_percentage.to_f
  end
end
