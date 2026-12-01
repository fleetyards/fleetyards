# frozen_string_literal: true

json.id api_token.id
json.name api_token.name
json.token_prefix api_token.token_prefix
json.resource_access api_token.resource_access
json.access_level api_token.access_level
json.expires_at api_token.expires_at&.utc&.iso8601
json.revoked_at api_token.revoked_at&.utc&.iso8601
json.last_used_at api_token.last_used_at&.utc&.iso8601
json.last_used_ip api_token.last_used_ip
json.expired api_token.expired?
json.revoked api_token.revoked?

json.partial! "api/shared/dates", record: api_token
