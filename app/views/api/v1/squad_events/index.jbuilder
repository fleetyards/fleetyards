# frozen_string_literal: true

json.array! @squad_events do |entry|
  json.id entry.id
  json.occurrence_date entry.occurrence_date
  json.title entry.title
  json.fleet do
    json.id entry.fleet.id
    json.name entry.fleet.name
    json.slug entry.fleet.slug
  end
  json.opens_at entry.opens_at.utc.iso8601
  json.starts_at entry.starts_at.utc.iso8601
  json.ends_at entry.ends_at.utc.iso8601
  json.left @left_keys.include?(entry.key)
end
