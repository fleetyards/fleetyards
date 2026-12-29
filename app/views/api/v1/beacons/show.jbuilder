# frozen_string_literal: true

json.partial! "api/v1/beacons/beacon", beacon: @beacon,
  fleet_ids: current_resource_owner.fleet_memberships.kept.accepted.pluck(:fleet_id)
