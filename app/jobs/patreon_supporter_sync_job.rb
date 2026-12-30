# frozen_string_literal: true

class PatreonSupporterSyncJob < ::ApplicationJob
  sidekiq_options queue: "loaders", retry: 3

  COALESCE_WINDOW = 30.seconds
  COALESCE_KEY = "patreon_supporter_sync:scheduled"

  # One run reads every member, so a burst of events needs only one. The claim
  # is taken before the job is scheduled and lapses before the job is due, so an
  # event it swallows always precedes the read that covers it.
  def self.perform_soon
    return unless Rails.cache.write(COALESCE_KEY, true, unless_exist: true, expires_in: COALESCE_WINDOW)

    perform_in(COALESCE_WINDOW)
  end

  def self.configured?
    Rails.application.credentials.dig(:patreon, :access_token).present? &&
      Rails.application.credentials.dig(:patreon, :campaign_id).present?
  end

  def perform
    unless self.class.configured?
      Rails.logger.info("[PatreonSupporterSync] skipped — patreon credentials not configured")
      return
    end

    stats = Patreon::SupporterImporter.call
    Rails.logger.info("[PatreonSupporterSync] #{stats}")

    # The importer records what was paid and nothing else; entitlement is
    # decided from the result. Already in the background, so it runs here
    # rather than through SyncJob.
    Subscriptions::Sync.call

    stats
  rescue Patreon::Error => e
    Appsignal.report_error(e)
  end
end
