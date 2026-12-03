# frozen_string_literal: true

json.tracks do
  json.array! @tracks do |track|
    json.id track.id
    json.name track.name
  end
end

json.items do
  json.array! @fleet_awards do |fleet_award|
    json.partial! "api/v1/fleet_awards/fleet_award", fleet_award: fleet_award
    json.holder_count @holder_counts.fetch(fleet_award.id, 0)
  end
end
