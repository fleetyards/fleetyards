# frozen_string_literal: true

entries = ::FleetAwardCatalogue.entries

json.awards do
  json.array! entries do |entry|
    json.key entry.key
    json.kind entry.kind
    json.name ::FleetAwardCatalogue.name(entry.key)
    json.description ::FleetAwardCatalogue.description(entry.key)
    json.symbol entry.symbol
    json.adopted @adopted_keys.include?(entry.key)
  end
end

json.tracks do
  json.array! ::FleetAwardCatalogue::TRACKS do |track|
    json.key track.key
    json.name ::FleetAwardCatalogue.track_name(track.key)
    json.symbol track.symbol
    json.adopted @adopted_keys.include?(track.key)
    json.steps(track.steps.map { |step| ::FleetAwardCatalogue.step_name(track.key, step) })
  end
end
