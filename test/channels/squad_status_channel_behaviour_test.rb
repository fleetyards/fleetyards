# frozen_string_literal: true

require "test_helper"

# Named for the behaviour rather than the channel: the asyncapi suite owns
# `SquadStatusChannelTest`.
class SquadStatusChannelBehaviourTest < ActionCable::Channel::TestCase
  tests SquadStatusChannel

  setup do
    Squad.reset!
    UserPresence.reset!
    @user = create(:user)
    @squad = Squad.create!(@user)
  end

  teardown do
    Squad.reset!
    UserPresence.reset!
  end

  def token(scopes: "game:live", **attributes)
    create(:oauth_access_token, resource_owner_id: @user.id, scopes:, **attributes)
  end

  def connect_with(oauth_token: nil, user: @user, present: true)
    stub_connection(current_user: user, oauth_token:)
    connection.define_singleton_method(:counts_as_present?) { present }
    connection.define_singleton_method(:presence_token) { "overlay-1" }
  end

  def status(**overrides)
    {"condition" => "ok", "health" => {"current" => 92, "max" => 100}}.merge(overrides.stringify_keys)
  end

  test "a member streams the squad" do
    connect_with

    subscribe code: @squad.code

    assert subscription.confirmed?
    assert_has_stream @squad.stream
  end

  test "a member with a game:live token streams the squad" do
    connect_with(oauth_token: token)

    subscribe code: @squad.code

    assert subscription.confirmed?
  end

  test "a token without game:live is refused" do
    connect_with(oauth_token: token(scopes: "game:write hangar"))

    subscribe code: @squad.code

    assert subscription.rejected?
  end

  test "someone outside the squad is refused" do
    connect_with(user: create(:user))

    subscribe code: @squad.code

    assert subscription.rejected?
  end

  test "an unknown code is refused" do
    connect_with

    subscribe code: "ZZZZZZ"

    assert subscription.rejected?
  end

  test "publish stores and broadcasts the sanitised status with the user" do
    connect_with
    subscribe code: @squad.code

    assert_broadcasts(@squad.stream, 1) do
      perform :publish, status: status(heartRate: 999, secret: "x", health: {"current" => -5, "max" => 100})
    end

    stored = @squad.statuses[@user.id]["status"]
    assert_equal 300, stored["heartRate"]
    assert_equal 0, stored["health"]["current"]
    assert_not stored.key?("secret")
  end

  test "publish keeps whether the ship is under fire, and nothing that is not a boolean" do
    connect_with
    subscribe code: @squad.code

    {true => true, false => false, "yes" => nil, nil => nil}.each do |sent, kept|
      perform :publish, status: status(ship: {"className" => "ANVL_Carrack", "underFire" => sent})

      ship = @squad.statuses[@user.id]["status"]["ship"]
      assert ship.key?("underFire")
      kept.nil? ? assert_nil(ship["underFire"]) : assert_equal(kept, ship["underFire"])
    end
  end

  test "publish keeps a quantum jump, clamped and without anything else" do
    connect_with
    subscribe code: @squad.code
    destination = {"id" => "BaijiniPoint", "displayName" => "Baijini Point"}

    {
      {"etaSeconds" => 83.4, "destination" => destination} => {"etaSeconds" => 83.4, "destination" => destination},
      {"etaSeconds" => 999_999, "destination" => {"id" => "no spaces"}, "speed" => 1} => {"etaSeconds" => 86_400, "destination" => nil},
      {} => {"etaSeconds" => nil, "destination" => nil},
      "yes" => nil,
      nil => nil
    }.each do |sent, kept|
      perform :publish, status: status(quantumTravel: sent)

      stored = @squad.statuses[@user.id]["status"]
      assert stored.key?("quantumTravel")
      kept.nil? ? assert_nil(stored["quantumTravel"]) : assert_equal(kept, stored["quantumTravel"])
    end
  end

  test "publish keeps the game server, and nothing that is not an identifier" do
    connect_with
    subscribe code: @squad.code

    {"pub_euw1b_13459838_110" => "pub_euw1b_13459838_110", "no spaces" => nil, 42 => nil, nil => nil}.each do |sent, kept|
      perform :publish, status: status(shard: sent)

      stored = @squad.statuses[@user.id]["status"]
      assert stored.key?("shard")
      kept.nil? ? assert_nil(stored["shard"]) : assert_equal(kept, stored["shard"])
    end
  end

  test "publish keeps the location's path, its deepest steps and only places" do
    connect_with
    subscribe code: @squad.code
    stanton = {"id" => "Stanton", "displayName" => "Stanton"}
    lorville = {"id" => "Lorville", "displayName" => "Lorville"}
    deep = (1..10).map { |i| {"id" => "Step#{i}"} }

    {
      [stanton, {"id" => "no spaces"}, "Hurston", lorville] => [stanton, lorville],
      deep => deep.last(SquadStatus::MAX_PATH).map { |step| step.merge("displayName" => nil) },
      "Stanton" => [],
      nil => []
    }.each do |sent, kept|
      perform :publish, status: status(location: lorville.merge("hierarchy" => sent))

      assert_equal lorville.merge("hierarchy" => kept), @squad.statuses[@user.id]["status"]["location"]
    end
  end

  test "publishing keeps the squad findable for a member who only watches" do
    watcher = create(:user)
    Squad.join(@squad.code, watcher)
    Squad.redis.expire(Squad.user_key(watcher.id), 5)

    connect_with
    subscribe code: @squad.code
    perform :publish, status: status

    assert_operator Squad.redis.ttl(Squad.user_key(watcher.id)), :>, 5
    assert_equal @squad.code, Squad.current_code(watcher.id)
  end

  test "publishing does not bring back the key of someone who left" do
    leaver = create(:user)
    Squad.join(@squad.code, leaver)
    Squad.leave(leaver)

    connect_with
    subscribe code: @squad.code
    perform :publish, status: status

    assert_nil Squad.current_code(leaver.id)
  end

  test "publish broadcasts a status message" do
    connect_with
    subscribe code: @squad.code

    perform :publish, status: status

    message = broadcasts(@squad.stream).map { JSON.parse(it) }.last
    assert_equal "status", message["type"]
    assert_equal @user.id, message["user"]["id"]
    assert_equal "ok", message["status"]["condition"]
    assert_predicate message["at"], :present?
  end

  test "publish drops a payload over 2 KB" do
    connect_with
    subscribe code: @squad.code

    assert_no_broadcasts(@squad.stream) do
      perform :publish, status: status(location: {"id" => "Nyx1", "displayName" => "x" * 3000})
    end
  end

  test "publish drops more than four updates a second" do
    connect_with
    subscribe code: @squad.code

    freeze_time do
      assert_broadcasts(@squad.stream, 4) do
        6.times { perform :publish, status: status }
      end
    end
  end

  test "publish is ignored once the user has left" do
    connect_with
    subscribe code: @squad.code
    Squad.join(@squad.code, create(:user))
    @squad.remove(@user)

    assert_no_broadcasts(@squad.stream) do
      perform :publish, status: status
    end
  end

  test "a status times out" do
    connect_with
    subscribe code: @squad.code
    perform :publish, status: status

    Squad.redis.expire(@squad.send(:status_key, @user.id), 1)
    sleep 1.1

    assert_empty @squad.statuses
  end

  test "relaying the user's own left stops the stream" do
    connect_with
    subscribe code: @squad.code

    subscription.send(:relay, {"type" => "left", "user" => {"id" => @user.id}})

    assert_no_streams
  end

  test "a revoked token closes the connection on the next check" do
    oauth_token = token
    connect_with(oauth_token:)
    subscribe code: @squad.code
    closed = []
    connection.define_singleton_method(:close) { |**options| closed << options }

    oauth_token.revoke
    subscription.send(:check_access)

    assert_equal 1, closed.size
    assert closed.first[:reconnect]
  end

  test "an expired token closes the connection on the next check" do
    oauth_token = token
    connect_with(oauth_token:)
    subscribe code: @squad.code
    closed = []
    connection.define_singleton_method(:close) { |**options| closed << options }

    travel 3.hours do
      subscription.send(:check_access)
    end

    assert_equal 1, closed.size
  end

  test "a live token keeps the connection open" do
    connect_with(oauth_token: token)
    subscribe code: @squad.code
    closed = []
    connection.define_singleton_method(:close) { |**options| closed << options }

    subscription.send(:check_access)

    assert_empty closed
  end

  test "a token connection that only listens is not made present" do
    connect_with(oauth_token: token, present: false)
    subscribe(code: @squad.code)

    subscription.send(:heartbeat)

    assert_not UserPresence.online?(@user.id)
  end

  test "a token connection keeps its presence alive" do
    connect_with(oauth_token: token)
    subscribe code: @squad.code

    subscription.send(:heartbeat)

    assert UserPresence.online?(@user.id)
  end

  test "a deleted token closes the connection on the next check" do
    oauth_token = token
    connect_with(oauth_token:)
    subscribe code: @squad.code
    closed = []
    connection.define_singleton_method(:close) { |**options| closed << options }

    Oauth::AccessToken.where(id: oauth_token.id).delete_all
    subscription.send(:check_access)

    assert_equal 1, closed.size
  end

  test "rejoining the same squad starts the stream again" do
    connect_with
    subscribe code: @squad.code
    Squad.join(@squad.code, create(:user))
    subscription.send(:relay, {"type" => "left", "user" => {"id" => @user.id}})
    assert_no_streams

    Squad.join(@squad.code, @user)
    subscription.send(:check_access)

    assert_has_stream @squad.stream
  end
end
