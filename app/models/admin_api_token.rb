# frozen_string_literal: true

class AdminApiToken < ApplicationRecord
  SECRET_PREFIX = "fya_"
  ACCESS_LEVELS = %w[read read_write].freeze
  LIFETIME_DAYS = [7, 30, 90, 365].freeze
  NAME_MAX_LENGTH = 100
  USAGE_WRITE_INTERVAL = 15.minutes

  # Privileges whose endpoints refuse tokens or are only mounted behind the
  # session, so a token listing them could never use them.
  UNAVAILABLE_PRIVILEGES = %w[admins oauth_applications pghero maintenance].freeze
  PRIVILEGES = (AdminUser::AVAILABLE_PRIVILEGES - UNAVAILABLE_PRIVILEGES).freeze

  # Failed attempts per address before the admin API refuses its tokens.
  FAILED_ATTEMPT_BAN = {maxretry: 10, findtime: 10.minutes, bantime: 1.hour}.freeze

  # GET, HEAD and OPTIONS. Admin policies grant everything on a resource to
  # whoever holds it, so read-only can only be enforced on the request itself.
  SAFE_METHODS = %w[GET HEAD OPTIONS].freeze

  belongs_to :admin_user

  # Set by `generate`, readable only on the instance that created the token.
  attr_reader :secret

  validates :name, presence: true, length: {maximum: NAME_MAX_LENGTH}
  validates :access_level, inclusion: {in: ACCESS_LEVELS}
  validates :token_digest, presence: true, uniqueness: true
  validates :resource_access, presence: true
  validate :resources_are_known
  validate :resources_are_held_by_admin, on: :create
  validate :expiry_in_the_future, on: :create

  scope :active, -> { where(revoked_at: nil).where("expires_at IS NULL OR expires_at > ?", Time.current) }

  def self.digest(secret)
    OpenSSL::HMAC.hexdigest("SHA256", digest_key, secret.to_s)
  end

  # Derived from secret_key_base, so every environment has a key without a new
  # credential, and rotating that base invalidates every token with it.
  def self.digest_key
    @digest_key ||= Rails.application.key_generator.generate_key("admin_api_token_digest", 32)
  end

  # Any token the secret belongs to, usable or not: an expired token is a
  # forgotten client, not someone guessing, and is told apart by the caller.
  def self.find_by_secret(secret)
    return if secret.blank? || !secret.start_with?(SECRET_PREFIX)

    includes(:admin_user).find_by(token_digest: digest(secret))
  end

  def self.authenticate(secret)
    token = find_by_secret(secret)
    token if token&.usable?
  end

  def self.ban_key(ip)
    "admin-api-token:#{ip}"
  end

  # The token is only checked in the controller, so a failure is only known
  # there; rack-attack's blocklist reads the ban this builds up.
  def self.record_failed_attempt(ip)
    Rack::Attack::Fail2Ban.filter(ban_key(ip), **FAILED_ATTEMPT_BAN) { true }
  end

  def self.banned?(ip)
    Rack::Attack::Fail2Ban.banned?(ban_key(ip))
  end

  def generate
    @secret = "#{SECRET_PREFIX}#{SecureRandom.base58(40)}"
    self.token_digest = self.class.digest(@secret)
    self.token_prefix = @secret.first(SECRET_PREFIX.length + 6)
    self
  end

  def expires_in_days=(days)
    self.expires_at = days.present? ? days.to_i.days.from_now : nil
    @expires_in_days = days
  end

  def resource_access=(privileges)
    super(Array(privileges).map(&:to_s).compact_blank.uniq)
  end

  def revoked?
    revoked_at.present?
  end

  def expired?
    expires_at.present? && expires_at <= Time.current
  end

  def usable?
    !revoked? && !expired?
  end

  def read_only?
    access_level == "read"
  end

  def allows_method?(method)
    !read_only? || SAFE_METHODS.include?(method.to_s.upcase)
  end

  def allows?(privilege)
    resource_access.include?(privilege.to_s)
  end

  # Skips validation: a token listing a privilege that has since been renamed
  # or withdrawn must still be revocable.
  def revoke!
    update_columns(revoked_at: Time.current, updated_at: Time.current) unless revoked?
  end

  # A polling client would otherwise write on every request; a quarter-hour
  # resolution is plenty to tell a live token from a forgotten one. A new
  # address is written at once, since that is what points at a leaked token.
  def touch_usage!(ip)
    return if last_used_ip == ip && last_used_at.present? && last_used_at > USAGE_WRITE_INTERVAL.ago

    update_columns(last_used_at: Time.current, last_used_ip: ip)
  end

  private def resources_are_known
    unknown = resource_access - AdminUser::AVAILABLE_PRIVILEGES
    errors.add(:resource_access, :unknown, privileges: unknown.join(", ")) if unknown.any?

    unavailable = resource_access & UNAVAILABLE_PRIVILEGES
    errors.add(:resource_access, :not_available, privileges: unavailable.join(", ")) if unavailable.any?
  end

  private def resources_are_held_by_admin
    return if admin_user.blank?

    missing = resource_access.reject { |privilege| admin_user.holds_privilege?(privilege) }
    errors.add(:resource_access, :not_held, privileges: missing.join(", ")) if missing.any?
  end

  private def expiry_in_the_future
    if @expires_in_days.present? && !LIFETIME_DAYS.include?(@expires_in_days.to_i)
      errors.add(:expires_at, :invalid_lifetime)
    elsif expires_at.present? && expires_at <= Time.current
      errors.add(:expires_at, :in_the_past)
    end
  end
end
