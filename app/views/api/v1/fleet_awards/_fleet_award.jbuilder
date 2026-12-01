# frozen_string_literal: true

json.id fleet_award.id
json.kind fleet_award.kind
json.name fleet_award.name
json.description fleet_award.description
json.color fleet_award.color
json.symbol fleet_award.symbol
json.track_id fleet_award.fleet_award_track_id
json.catalogue_key fleet_award.catalogue_key

if fleet_award.icon.attached?
  json.icon do
    json.partial! "api/v1/shared/file", record: fleet_award, attr: :icon
  end
else
  json.icon nil
end

json.partial! "api/shared/dates", record: fleet_award
