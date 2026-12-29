# frozen_string_literal: true

fleet_ids = @fleets.map(&:id)

if @own
  json.own { json.partial! "api/v1/beacons/beacon", beacon: @own, fleet_ids: }
else
  json.own nil
end
json.beacons @beacons, partial: "api/v1/beacons/beacon", as: :beacon, locals: {fleet_ids:}
json.fleets @fleets, partial: "api/v1/beacons/fleet", as: :fleet
