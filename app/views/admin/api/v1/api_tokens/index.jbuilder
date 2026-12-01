# frozen_string_literal: true

json.array! @api_tokens, partial: "admin/api/v1/api_tokens/api_token", as: :api_token
