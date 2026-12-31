# frozen_string_literal: true

mine = marker.user_id == current_resource_owner.id

json.id marker.id
json.name marker.name
json.note marker.note
json.kind marker.kind
json.received mine && marker.received
json.position marker.position
json.squad squad_code.present? && marker.squad_code == squad_code
if marker.location
  json.location { json.partial! "api/v1/locations/link", location: marker.location }
end
json.path paths[marker.location_id] || []
# Merged rather than set: `Jbuilder.ignore_nil` would drop the nulls. Which ship
# it moves with is only the owner's business.
json.merge!({near: marker.near, ship: (marker.ship if mine), **(marker.location ? {} : {location: nil})})
