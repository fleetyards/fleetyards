# frozen_string_literal: true

mine = beacon.user_id == current_resource_owner.id
helping = beacon.helper?(current_resource_owner)

json.id beacon.id
json.kind beacon.kind
json.note beacon.note
json.reward beacon.reward
json.user { json.partial! "api/v1/squads/user", user: beacon.user }
json.squad beacon.squad_code.present?
# Like the fleets, told to those it is true for.
json.friends beacon.friends && (mine || friend_ids.include?(beacon.user_id))
# Only the fleets both are in: the others are the caller's own business.
json.fleets beacon.fleets.select { |fleet| mine || fleet_ids.include?(fleet.id) } do |fleet|
  json.partial! "api/v1/beacons/fleet", fleet:
end
json.place beacon.place
# To the metre only for whoever is on the way.
json.position((mine || helping) ? beacon.position : nil)
json.shard beacon.shard
json.helpers_wanted beacon.helpers_wanted
json.helper_count beacon.helpers.size
# The others only learn of those they know anyway.
json.helpers beacon.helpers.select { |response| mine || response.user_id == current_resource_owner.id || known_ids.include?(response.user_id) }.sort_by(&:updated_at) do |response|
  json.partial! "api/v1/squads/user", user: response.user
end
json.helping helping
json.declined beacon.declined?(current_resource_owner)
json.created_at beacon.created_at.utc.iso8601
json.expires_at beacon.expires_at.utc.iso8601
