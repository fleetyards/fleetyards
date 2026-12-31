# frozen_string_literal: true

require "doorkeeper"

# Since Doorkeeper 6, force_pkce covers confidential clients as well. They
# authenticate with their secret when they exchange the code, the API guide only
# recommends PKCE to them, and registered applications sign in without it.
#
# A confidential client that does send a challenge is still held to it.
module CoreExtensions
  module Doorkeeper
    module ConfidentialClientPkce
      module PreAuthorization
        private def validate_code_challenge
          client.confidential || super
        end
      end

      module AuthorizationCodeRequest
        private def validate_params
          return super if !client&.confidential || grant&.uses_pkce?

          @missing_param = :redirect_uri if redirect_uri.blank?
          @missing_param.nil?
        end
      end
    end
  end
end

Doorkeeper::OAuth::PreAuthorization.prepend(
  CoreExtensions::Doorkeeper::ConfidentialClientPkce::PreAuthorization
)
Doorkeeper::OAuth::AuthorizationCodeRequest.prepend(
  CoreExtensions::Doorkeeper::ConfidentialClientPkce::AuthorizationCodeRequest
)
