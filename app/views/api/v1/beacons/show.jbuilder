# frozen_string_literal: true

# Only ever shown to the caller or a helper, who see every helper.
json.partial! "api/v1/beacons/beacon", beacon: @beacon,
  fleet_ids: Beacon.fleets_of(current_resource_owner).ids,
  friend_ids: current_resource_owner.friends.ids,
  known_ids: []
