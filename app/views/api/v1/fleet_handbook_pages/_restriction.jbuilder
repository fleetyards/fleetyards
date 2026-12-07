# frozen_string_literal: true

if fleet_handbook_page.min_fleet_role.present?
  json.min_fleet_role do
    json.id fleet_handbook_page.min_fleet_role.id
    json.name fleet_handbook_page.min_fleet_role.name
  end
else
  json.min_fleet_role nil
end

if fleet_handbook_page.min_fleet_award.present?
  json.min_fleet_award do
    json.id fleet_handbook_page.min_fleet_award.id
    json.name fleet_handbook_page.min_fleet_award.name
    json.track_id fleet_handbook_page.min_fleet_award.fleet_award_track_id
    json.track_name fleet_handbook_page.min_fleet_award.fleet_award_track&.name
  end
else
  json.min_fleet_award nil
end
