# frozen_string_literal: true

json.id fleet_event.id
json.slug fleet_event.slug
json.title fleet_event.title
json.status fleet_event.status
json.starts_at fleet_event.starts_at&.utc&.iso8601
