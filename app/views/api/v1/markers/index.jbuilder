# frozen_string_literal: true

json.markers @markers do |marker|
  json.partial! "api/v1/markers/marker", marker:, paths: @paths
end
json.shared @shared do |marker|
  json.partial! "api/v1/markers/marker", marker:, paths: @paths
  json.user { json.partial! "api/v1/squads/user", user: marker.user }
end
json.fleets @fleets, partial: "api/v1/beacons/fleet", as: :fleet
json.friend_count friend_ids.size
