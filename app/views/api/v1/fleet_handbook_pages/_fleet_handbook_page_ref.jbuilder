# frozen_string_literal: true

json.id fleet_handbook_page.id
json.title fleet_handbook_page.title
json.partial! "api/v1/fleet_handbook_pages/restriction", fleet_handbook_page: fleet_handbook_page
json.partial! "api/shared/dates", record: fleet_handbook_page
