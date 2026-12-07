# frozen_string_literal: true

json.items do
  json.array! @fleet_handbook_pages, partial: "api/v1/fleet_handbook_pages/fleet_handbook_page_ref", as: :fleet_handbook_page
end
