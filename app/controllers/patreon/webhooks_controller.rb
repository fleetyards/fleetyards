# frozen_string_literal: true

module Patreon
  # Patreon's webhook, used only as a signal that something changed. The payload
  # is never imported: retried events arrive late and out of order, while the
  # sync reads the current state of every member.
  #
  # Inherits ActionController::Base rather than ApplicationController for the
  # same reason Kofi::WebhooksController does: Patreon cannot supply the basic
  # auth credentials that protect staging.
  class WebhooksController < ActionController::Base
    SIGNATURE_HEADER = "X-Patreon-Signature"

    skip_forgery_protection

    def create
      return head :unauthorized unless verified?

      PatreonSupporterSyncJob.perform_soon

      head :ok
    end

    # HMAC-MD5 is Patreon's choice of algorithm, not ours.
    private def verified?
      return false if secret.blank?

      supplied = request.headers[SIGNATURE_HEADER].to_s
      expected = OpenSSL::HMAC.hexdigest("MD5", secret, request.raw_post)

      ActiveSupport::SecurityUtils.secure_compare(supplied, expected)
    end

    private def secret
      Rails.app.creds.option(:patreon, :webhook_secret).to_s
    end
  end
end
