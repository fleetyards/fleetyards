# frozen_string_literal: true

require "test_helper"

class FleetTeamFromTaskForceTest < ActionDispatch::IntegrationTest
  setup do
    Flipper.enable("fleet_mission_builder")
    Flipper.enable("fleet_task_forces")
    @admin = create(:user)
    @owner = create(:user)
    @fleet = create(:fleet, admins: [@admin], members: [@owner])
    @nyx = create(:location, name: "Nyx", kind: "system")
    @levski = create(:location, name: "Levski", kind: "station", system: @nyx, parent: @nyx)
    @task_force = create(:fleet_task_force, fleet: @fleet, name: "Nyx Picket", short_description: "On call in Nyx",
      home_location: @levski)
    @ready = station(@owner)
    @drydock = station(@admin, readiness: "drydock")
    @ready_ship = @task_force.team.mission_ships.find_by!(vehicle: @ready.vehicle)
    @ready_ship.mission_slots.create!(title: "Turret", position: 1)
    sign_in @admin
  end

  teardown do
    Flipper.disable("fleet_mission_builder")
    Flipper.disable("fleet_task_forces")
  end

  def station(user, readiness: "ready")
    vehicle = create(:vehicle, user:, model: create(:model, :in_game))
    FleetVehicle.find_or_create_by!(fleet: @fleet, vehicle:)
    create(:fleet_task_force_vehicle, fleet_task_force: @task_force, vehicle:, readiness:)
  end

  def build_team(event, **params)
    post "/api/v1/fleets/#{@fleet.slug}/events/#{event.slug}/teams",
      params: {title: "", sourceTaskForceId: @task_force.id, **params}, as: :json
  end

  test "an event team built from a task force fields its ready ships with their seats and keeps whose they are" do
    event = create(:fleet_event, :open, fleet: @fleet, created_by: @admin)

    build_team(event)

    assert_response :created
    team = event.fleet_event_teams.sole
    assert_equal "Nyx Picket", team.title
    assert_equal "On call in Nyx", team.description
    assert_equal @task_force.id, team.source_task_force_id
    assert_nil team.fleet_squadron_id

    ship = team.fleet_event_ships.sole
    assert_equal @ready.vehicle_id, ship.vehicle_id
    assert_equal %w[Pilot Turret], ship.fleet_event_slots.map(&:title)
    assert_empty event.fleet_event_signups

    rendered = response.parsed_body["ships"].sole
    assert_equal @owner.username, rendered.dig("vehicle", "username")
    assert_equal false, rendered["ownerSignedUp"]
  end

  test "an event ship tells whether its owner signed up" do
    event = create(:fleet_event, :open, fleet: @fleet, created_by: @admin)
    build_team(event)
    create(:fleet_event_signup, fleet_event: event,
      fleet_membership: @fleet.fleet_memberships.find_by!(user: @owner), fleet_event_slot: nil, status: "confirmed")

    get "/api/v1/fleets/#{@fleet.slug}/events/#{event.slug}"

    assert_response :ok
    assert_equal true, response.parsed_body["teams"].sole["ships"].sole["ownerSignedUp"]
  end

  test "a template team built from a task force keeps the kinds of ship, not the ships" do
    mission = create(:mission, fleet: @fleet)

    post "/api/v1/fleets/#{@fleet.slug}/missions/#{mission.slug}/teams",
      params: {title: "Picket", sourceTaskForceId: @task_force.id}, as: :json

    assert_response :created
    ship = mission.mission_teams.sole.mission_ships.sole
    assert_equal @ready.vehicle.model_id, ship.model_id
    assert_nil ship.vehicle_id
    assert_equal @task_force.id, mission.mission_teams.sole.source_task_force_id
  end

  test "refuses another fleet's task force" do
    event = create(:fleet_event, fleet: @fleet, created_by: @admin)
    other = create(:fleet_task_force)

    build_team(event, sourceTaskForceId: other.id)

    assert_response :bad_request
  end

  test "refuses a flight and a task force at once" do
    Flipper.enable("fleet_squadron_flights")
    squadron = create(:fleet_squadron, fleet: @fleet, flights_enabled: true)
    flight = create(:fleet_squadron_flight, fleet_squadron: squadron)
    event = create(:fleet_event, fleet: @fleet, created_by: @admin)

    build_team(event, sourceFlightId: flight.id)

    assert_response :bad_request
  ensure
    Flipper.disable("fleet_squadron_flights")
  end

  test "refuses a task force while task forces are not rolled out to the fleet" do
    Flipper.disable("fleet_task_forces")
    event = create(:fleet_event, fleet: @fleet, created_by: @admin)

    build_team(event)

    assert_response :forbidden
  end

  test "an event names the system it takes place in" do
    event = create(:fleet_event, fleet: @fleet, created_by: @admin, location_id: @levski.id)

    get "/api/v1/fleets/#{@fleet.slug}/events/#{event.slug}"

    assert_response :ok
    assert_equal @nyx.id, response.parsed_body.dig("linkedSystem", "id")
    assert_equal true, response.parsed_body["taskForceOwnersAttend"]
  end

  test "an officer switches off that owners have to attend" do
    event = create(:fleet_event, fleet: @fleet, created_by: @admin)

    put "/api/v1/fleets/#{@fleet.slug}/events/#{event.slug}", params: {taskForceOwnersAttend: false}, as: :json

    assert_response :ok
    assert_equal false, event.reload.task_force_owners_attend
  end

  test "the task force records when its ships were last fielded and the ops it went out on" do
    past = create(:fleet_event, fleet: @fleet, created_by: @admin, status: "completed", starts_at: 3.days.ago, ends_at: 3.days.ago + 2.hours)
    upcoming = create(:fleet_event, :open, fleet: @fleet, created_by: @admin)
    draft = create(:fleet_event, fleet: @fleet, created_by: @admin)
    [past, upcoming, draft].each { |event| build_team(event) }

    get "/api/v1/fleets/#{@fleet.slug}/task-forces/#{@task_force.slug}"

    assert_response :ok
    assert_equal [upcoming.slug, past.slug], response.parsed_body["deployments"].map { |entry| entry["slug"] }

    fielded = response.parsed_body["vehicles"].to_h { |entry| [entry.dig("vehicle", "id"), entry["lastFieldedAt"]] }
    assert_equal past.starts_at.utc.iso8601, fielded[@ready.vehicle_id]
    assert_nil fielded[@drydock.vehicle_id]
  end

  test "a task force whose lineup was never built still fields its ships with pilot seats" do
    @task_force.mission_team.destroy!
    event = create(:fleet_event, :open, fleet: @fleet, created_by: @admin)

    build_team(event)

    assert_response :created
    ship = event.fleet_event_teams.sole.fleet_event_ships.sole
    assert_equal ["pilot"], ship.fleet_event_slots.map(&:role)
  end

  test "an event ship keeps quiet about an owner who hides their ships" do
    @owner.update!(hide_owner: true)
    event = create(:fleet_event, :open, fleet: @fleet, created_by: @admin)

    build_team(event)

    assert_response :created
    assert_nil response.parsed_body["ships"].sole["ownerSignedUp"]
  end

  test "the owner hears their ship is fielded on an open event, once" do
    event = create(:fleet_event, :open, fleet: @fleet, created_by: @admin, title: "Nyx sweep")

    build_team(event)

    assert_response :created
    notification = Notification.where(user: @owner, notification_type: "fleet_task_force_ship_fielded").sole
    assert_includes notification.title, "Nyx sweep"
    assert_includes notification.title, "Nyx Picket"
    assert notification.body.present?
    refute Notification.exists?(user: @admin, notification_type: "fleet_task_force_ship_fielded")

    event.update!(status: "locked")
    event.update!(status: "open")

    assert_equal 1, Notification.where(user: @owner, notification_type: "fleet_task_force_ship_fielded").count
  end

  test "a draft tells nobody until it is published" do
    event = create(:fleet_event, fleet: @fleet, created_by: @admin, task_force_owners_attend: false)

    build_team(event)

    assert_response :created
    refute Notification.exists?(user: @owner, notification_type: "fleet_task_force_ship_fielded")

    event.publish!

    notification = Notification.where(user: @owner, notification_type: "fleet_task_force_ship_fielded").sole
    assert_nil notification.body
  end

  test "the usual crew of a task force seat is invited to it on the event" do
    crew = create(:user)
    membership = create(:fleet_membership, :accepted, fleet: @fleet, user: crew)
    @ready_ship.mission_slots.find_by!(title: "Turret").mission_slot_candidates.create!(fleet_member: membership, position: 0)
    event = create(:fleet_event, :open, fleet: @fleet, created_by: @admin)

    build_team(event)

    assert_response :created
    turret = event.fleet_event_teams.sole.fleet_event_ships.sole.fleet_event_slots.find_by!(title: "Turret")
    assert_equal [membership.id], turret.fleet_event_slot_candidates.map(&:fleet_membership_id)
    assert_equal "invited", turret.fleet_event_signups.sole.status
    assert_equal membership, turret.fleet_event_signups.sole.fleet_membership
  end

  test "whoever fields their own ship on a draft is not told about it when it is published" do
    own = station(@admin)
    own.update!(readiness: "ready")
    event = create(:fleet_event, fleet: @fleet, created_by: @admin)

    build_team(event)
    event.publish!

    refute Notification.exists?(user: @admin, notification_type: "fleet_task_force_ship_fielded")
    assert Notification.exists?(user: @owner, notification_type: "fleet_task_force_ship_fielded")
  end

  test "an event seat stops listing a member who leaves the fleet" do
    crew = create(:user)
    membership = create(:fleet_membership, :accepted, fleet: @fleet, user: crew)
    @ready_ship.mission_slots.find_by!(title: "Turret").mission_slot_candidates.create!(fleet_member: membership, position: 0)
    event = create(:fleet_event, fleet: @fleet, created_by: @admin)
    build_team(event)

    membership.discard!

    refute FleetEventSlotCandidate.exists?(fleet_membership_id: membership.id)
  end
end
