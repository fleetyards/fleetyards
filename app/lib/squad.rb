# frozen_string_literal: true

# Players sharing their live in-game status with each other, joined by a short
# code. A status is worthless seconds after it was sent, so nothing here
# touches Postgres: it all lives in the cable Redis database, every key on a
# TTL, and a squad nobody uses disappears by itself.
class Squad
  # No 0/O, 1/I/L: the code is read out over voice chat.
  CODE_ALPHABET = "23456789ABCDEFGHJKMNPQRSTUVWXYZ".chars.freeze
  CODE_LENGTH = 6
  CODE_FORMAT = /\A[#{CODE_ALPHABET.join}]{#{CODE_LENGTH}}\z/

  TTL = 12.hours.to_i

  # A member who stops sending fades out by themselves rather than waiting for
  # a leave that a crashed client never sends.
  STATUS_TTL = 15

  PUBLISHES_PER_SECOND = 4

  attr_reader :code

  class << self
    def create!(user)
      leave(user)

      code = claim_code(user)
      squad = new(code)
      squad.add(user)
      squad
    end

    def find(code)
      code = normalize(code)
      return if code.nil?

      squad = new(code)
      squad if squad.exists?
    end

    # A player is in at most one squad, so joining another leaves the first.
    def join(code, user)
      squad = find(code)
      return if squad.nil?

      previous = current_code(user.id)
      return unless squad.add(user)

      new(previous).remove(user) if previous.present? && previous != squad.code
      squad
    end

    def leave(user)
      code = current_code(user.id)
      return if code.nil?

      new(code).remove(user)
      code
    end

    def current_code(user_id)
      redis.get(user_key(user_id))
    end

    def normalize(code)
      code = code.to_s.strip.upcase
      code if code.match?(CODE_FORMAT)
    end

    # Counted per user rather than per connection, so a second socket does not
    # double the allowance.
    def publish_allowed?(user_id)
      key = "#{namespace}squad:rate:#{user_id}:#{Time.now.to_i}"
      count, _ = redis.multi do |tx|
        tx.incr(key)
        tx.expire(key, 2)
      end
      count <= PUBLISHES_PER_SECOND
    end

    def user_payload(user)
      JSON.parse(
        ApplicationController.renderer.render(
          partial: "api/v1/squads/user", locals: {user:}, formats: [:json], handlers: [:jbuilder]
        )
      )
    end

    def reset!
      keys = redis.scan_each(match: "#{namespace}squad:*").to_a + redis.scan_each(match: "#{namespace}user:*:squad").to_a
      redis.del(*keys) if keys.any?
    end

    def redis
      @redis ||= Redis.new(
        url: Rails.configuration.redis.url,
        db: Rails.configuration.redis.cable_db
      )
    end

    # Parallel test workers share one Redis, so each one owns its own keys.
    def namespace
      return "" unless Rails.env.test?

      "test-#{Process.pid}:"
    end

    def user_key(user_id)
      "#{namespace}user:#{user_id}:squad"
    end

    private def claim_code(user)
      10.times do
        code = Array.new(CODE_LENGTH) { CODE_ALPHABET[SecureRandom.random_number(CODE_ALPHABET.size)] }.join
        key = new(code).squad_key
        next unless redis.hsetnx(key, "created_by", user.id)

        redis.multi do |tx|
          tx.hset(key, "created_at", Time.current.iso8601)
          tx.expire(key, TTL)
        end
        return code
      end

      raise "No free squad code after 10 attempts"
    end
  end

  def initialize(code)
    @code = code
  end

  def exists?
    redis.exists?(squad_key)
  end

  def member?(user_id)
    redis.sismember(members_key, user_id)
  end

  def member_ids
    redis.smembers(members_key)
  end

  def expires_at
    ttl = redis.ttl(squad_key)
    Time.current + ttl if ttl.positive?
  end

  def created_by_id
    redis.hget(squad_key, "created_by")
  end

  def created_at
    value = redis.hget(squad_key, "created_at")
    Time.iso8601(value) if value
  end

  def stream
    "squad:#{code}"
  end

  # Checked and added in one step, so a join racing the last member's leave
  # cannot recreate the member set of a squad that is already gone. False when
  # the squad no longer exists.
  ADD_SCRIPT = <<~LUA
    if redis.call("EXISTS", KEYS[1]) == 0 then return -1 end
    local added = redis.call("SADD", KEYS[2], ARGV[1])
    redis.call("EXPIRE", KEYS[1], ARGV[2])
    redis.call("EXPIRE", KEYS[2], ARGV[2])
    return added
  LUA

  REMOVE_SCRIPT = <<~LUA
    local removed = redis.call("SREM", KEYS[2], ARGV[1])
    if redis.call("SCARD", KEYS[2]) == 0 then redis.call("DEL", KEYS[1], KEYS[2]) end
    return removed
  LUA

  def add(user)
    added = redis.eval(ADD_SCRIPT, keys: [squad_key, members_key], argv: [user.id, TTL])
    return false if added == -1

    touch(user.id)
    broadcast(type: "joined", user: self.class.user_payload(user)) if added == 1
    true
  end

  def remove(user)
    removed = redis.eval(REMOVE_SCRIPT, keys: [squad_key, members_key], argv: [user.id])
    redis.del(status_key(user.id))
    redis.del(self.class.user_key(user.id)) if self.class.current_code(user.id) == code
    broadcast(type: "left", user: self.class.user_payload(user)) if removed == 1
  end

  def publish_status(user_id, user_payload, status)
    at = Time.current.iso8601(3)
    redis.set(status_key(user_id), {status:, at:}.to_json, ex: STATUS_TTL)
    touch(user_id)
    broadcast(type: "status", user: user_payload, status:, at:)
  end

  # Statuses that have not timed out yet, by user id.
  def statuses
    ids = member_ids
    return {} if ids.empty?

    ids.zip(redis.mget(*ids.map { |id| status_key(id) }))
      .filter_map { |id, json| [id, JSON.parse(json)] if json }
      .to_h
  end

  def squad_key
    "#{namespace}squad:#{code}"
  end

  private def members_key
    "#{namespace}squad:#{code}:members"
  end

  private def status_key(user_id)
    "#{namespace}squad:#{code}:status:#{user_id}"
  end

  # Every member's own key is renewed along with the squad: somebody who only
  # watches never publishes, and losing the key would leave them a member of a
  # squad they can no longer be found in.
  private def touch(user_id)
    ids = member_ids
    redis.multi do |tx|
      tx.expire(squad_key, TTL)
      tx.expire(members_key, TTL)
      ids.each { |id| tx.expire(self.class.user_key(id), TTL) }
      tx.set(self.class.user_key(user_id), code, ex: TTL)
    end
  end

  private def broadcast(payload)
    ActionCable.server.broadcast(stream, payload)
  end

  private def redis
    self.class.redis
  end

  private def namespace
    self.class.namespace
  end
end
