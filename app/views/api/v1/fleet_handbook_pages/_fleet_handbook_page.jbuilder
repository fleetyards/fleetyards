# frozen_string_literal: true

json.partial! "api/v1/fleet_handbook_pages/fleet_handbook_page_ref", fleet_handbook_page: fleet_handbook_page
json.body fleet_handbook_page.body

if fleet_handbook_page.author.present?
  json.author do
    json.id fleet_handbook_page.author.id
    json.username fleet_handbook_page.author.username
    if fleet_handbook_page.author.shown_avatar.attached?
      json.avatar do
        json.partial! "api/v1/shared/file", record: fleet_handbook_page.author, attr: :shown_avatar
      end
    end
  end
else
  json.author nil
end
