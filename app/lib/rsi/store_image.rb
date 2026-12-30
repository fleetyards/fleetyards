# frozen_string_literal: true

require "open-uri"

module Rsi
  # The picture RSI shows for an item in a user's hangar. Its URL comes from the
  # user's own sync request and the picture ends up on a public record, so only
  # RSI's image hosts are ever asked: any other URL could aim the worker at an
  # internal host and publish the answer.
  class StoreImage
    HOSTS = %w[robertsspaceindustries.com media.robertsspaceindustries.com].freeze
    CONTENT_TYPES = %w[image/jpeg image/png image/webp].freeze

    def self.allowed_url?(url)
      uri = URI.parse(url.to_s)

      uri.is_a?(URI::HTTPS) && uri.port == URI::HTTPS::DEFAULT_PORT && uri.userinfo.nil? &&
        HOSTS.include?(uri.host.to_s.downcase) && CONTENT_TYPES.include?(content_type(uri))
    rescue URI::InvalidURIError
      false
    end

    def self.content_type(uri)
      Marcel::MimeType.for(name: File.basename(uri.path))
    end
    private_class_method :content_type

    def self.attach(record, url)
      return if url.blank?

      unless allowed_url?(url)
        Rails.logger.warn "Store image refused for #{record.class}##{record.id}: not an RSI image URL"
        return
      end

      uri = URI.parse(url)
      # A redirect could leave the hosts checked above.
      file = uri.open(redirect: false, open_timeout: 5, read_timeout: 30)
      record.store_image.attach(io: file, filename: File.basename(uri.path), content_type: content_type(uri))
    end
  end
end
