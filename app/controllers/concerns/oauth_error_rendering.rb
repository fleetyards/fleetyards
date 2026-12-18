# frozen_string_literal: true

# A token that is valid but lacks a scope answers 403, not 401 (RFC 6750,
# section 3.1). Clients treat a 401 as an expired token and refresh it, which
# never adds a scope, so they would retry forever.
module OauthErrorRendering
  extend ActiveSupport::Concern

  included do
    rescue_from Doorkeeper::Errors::TokenUnknown,
      Doorkeeper::Errors::TokenExpired,
      Doorkeeper::Errors::TokenRevoked do |exception|
      render json: {code: "unauthorized", message: exception.message}, status: :unauthorized
    end

    rescue_from Doorkeeper::Errors::TokenForbidden do |exception|
      response.headers["WWW-Authenticate"] = exception.response.headers["WWW-Authenticate"]
      render json: {code: "insufficient_scope", message: exception.message}, status: :forbidden
    end
  end
end
