# frozen_string_literal: true

require "test_helper"

# Where a connection starts and stops counting. The fan-out itself is covered by
# Presence::BroadcastTransitionJobTest — what matters here is that a signed-in
# socket registers, an anonymous one does not, and a reload stays quiet.
class ApplicationCable::ConnectionTest < ActionCable::Connection::TestCase
  # Devise puts the identities on the Rack env rather than in the session, so a
  # connection test has to supply the same thing warden would.
  class WardenDouble
    def initialize(user: nil, admin_user: nil)
      @identities = {user: user, admin_user: admin_user}
    end

    def user(scope)
      @identities[scope]
    end
  end

  setup do
    UserPresence.reset!
    Sidekiq::Testing.fake!
    Sidekiq::Job.clear_all

    @user = create(:user)
  end

  teardown do
    UserPresence.reset!
    Sidekiq::Job.clear_all
  end

  def connect_as(user)
    connect env: {"warden" => WardenDouble.new(user: user)}
  end

  test "a signed-in connection counts as present and announces itself once" do
    connect_as(@user)

    assert UserPresence.online?(@user.id)
    assert_equal 1, Presence::BroadcastTransitionJob.jobs.size
    assert_equal [@user.id], Presence::BroadcastTransitionJob.jobs.first["args"]
  end

  test "an anonymous connection records nothing" do
    connect env: {"warden" => WardenDouble.new}

    assert_empty UserPresence.online_user_ids
    assert_equal 0, Presence::BroadcastTransitionJob.jobs.size
  end

  test "a second tab announces nothing" do
    connect_as(@user)
    Presence::BroadcastTransitionJob.jobs.clear

    connect_as(@user)

    assert_equal 0, Presence::BroadcastTransitionJob.jobs.size
  end

  test "each connection gets a handle of its own" do
    connect_as(@user)
    first = connection.presence_token

    connect_as(@user)

    refute_equal first, connection.presence_token
  end

  test "disconnecting leaves a grace tail and schedules the check" do
    connect_as(@user)

    disconnect

    assert UserPresence.online?(@user.id), "the grace tail should still count"
    assert_equal 1, Presence::OfflineCheckJob.jobs.size
    assert_equal [@user.id], Presence::OfflineCheckJob.jobs.first["args"]
  end

  test "the grace tail runs out on its own" do
    connect_as(@user)

    disconnect

    travel UserPresence::GRACE + 1.second do
      refute UserPresence.online?(@user.id)
    end
  end

  def bearer(token)
    {"Authorization" => "Bearer #{token.token}"}
  end

  def token_for(user, **attributes)
    create(:oauth_access_token, resource_owner_id: user.id, scopes: "game:live", **attributes)
  end

  test "a valid bearer token identifies its user and keeps the token" do
    token = token_for(@user)

    connect headers: bearer(token)

    assert_equal @user, connection.current_user
    assert_equal token, connection.oauth_token
  end

  test "a token without game:live does not count as present" do
    connect headers: bearer(token_for(@user, scopes: "public profile:read"))

    assert_not UserPresence.online?(@user.id)
    assert_equal 0, Presence::BroadcastTransitionJob.jobs.size
  end

  test "a game:live token connection counts as present" do
    connect headers: bearer(token_for(@user))

    assert UserPresence.online?(@user.id)
  end

  test "a token connection that only listens does not count as present" do
    connect headers: bearer(token_for(@user)).merge("X-Fleetyards-Presence" => "off")

    assert_not UserPresence.online?(@user.id)

    disconnect

    assert_equal 0, Presence::OfflineCheckJob.jobs.size
  end

  test "an expired token is refused" do
    token = token_for(@user, created_at: 3.hours.ago, expires_in: 2.hours)

    assert_reject_connection { connect headers: bearer(token) }
  end

  test "a revoked token is refused" do
    token = token_for(@user, revoked_at: 1.minute.ago)

    assert_reject_connection { connect headers: bearer(token) }
  end

  test "an unknown token is refused" do
    assert_reject_connection { connect headers: {"Authorization" => "Bearer not-a-token"} }
  end

  test "a token beside a session makes a token connection" do
    other = create(:user)
    token = token_for(other)

    connect headers: bearer(token), env: {"warden" => WardenDouble.new(user: @user)}

    assert_equal other, connection.current_user
    assert_equal token, connection.oauth_token
  end

  test "a bearer token does not stand in for an allowed origin" do
    token = token_for(@user)
    allowed = ActionCable.server.config.allowed_request_origins.first

    {nil => false, "https://elsewhere.example" => false, allowed => true}.each do |origin, accepted|
      env = Rack::MockRequest.env_for("/cable", "HTTP_AUTHORIZATION" => "Bearer #{token.token}", "HTTP_ORIGIN" => origin)
      candidate = ApplicationCable::Connection.new(ActionCable.server, env)

      assert_equal accepted, candidate.send(:allow_request_origin?), "origin #{origin.inspect}"
    end
  end

  test "a session connection carries no token" do
    connect_as(@user)

    assert_nil connection.oauth_token
  end
end
