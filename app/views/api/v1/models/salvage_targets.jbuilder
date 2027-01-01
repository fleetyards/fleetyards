# frozen_string_literal: true

json.disintegration_max_radius @salvager&.disintegration&.dig("max_radius")
json.fracture_max_radius @salvager&.fracture&.dig("max_radius")
json.targets @targets do |(target, radius)|
  reach = @salvager.reach(radius)

  json.slug target.slug
  json.name target.name
  json.hull_radius radius
  json.action reach.action
  json.seconds reach.seconds
end
