# frozen_string_literal: true

json.partial! "api/v1/beacons/beacon", beacon: @beacon,
  fleet_ids: Beacon.fleets_of(current_resource_owner).ids,
  friend_ids: current_resource_owner.friends.ids,
  known_ids: Beacon.known_to(current_resource_owner, @beacon.helpers.map(&:user_id))
