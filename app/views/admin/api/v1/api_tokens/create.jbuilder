# frozen_string_literal: true

json.token do
  json.partial! "admin/api/v1/api_tokens/api_token", api_token: @api_token
end
# The only response that ever carries the secret.
json.secret @api_token.secret
