# frozen_string_literal: true

json.id saved_filter.id
json.path saved_filter.path
json.name saved_filter.name
json.query saved_filter.query
json.created_at saved_filter.created_at&.utc&.iso8601
json.updated_at saved_filter.updated_at&.utc&.iso8601
