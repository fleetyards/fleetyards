# frozen_string_literal: true

json.partial!("api/v1/vehicle_loadouts/vehicle_loadout", vehicle_loadout: loadout)
# Whether the owner flies it, or shows it in their hangar, is theirs to say.
json.active false
json.public false

json.burst_dps LoadoutStat.for_environment(loadout.loadout_stats)&.burst_dps

json.model do
  json.id loadout.model.id
  json.name loadout.model.name
  json.slug loadout.model.slug
  json.manufacturer_name loadout.model.manufacturer&.name
  if loadout.model.store_image.attached?
    json.store_image do
      json.partial! "api/v1/shared/file", record: loadout.model, attr: :store_image
    end
  end
end

json.owner do
  json.username loadout.user.username
  json.public_hangar loadout.user.public_hangar
end
