# frozen_string_literal: true

require "test_helper"

# These endpoints render a partial reaching for a dozen associations, and the
# ship partial alone renders twenty attachments -- each two queries per row
# unpreloaded. That made the hangar issue 47,937 queries for 5,992 vehicles.
#
# What is asserted is that the count does not grow with the number of rows,
# rather than a fixed budget: the number moves whenever a partial gains a field,
# and a budget would either be re-baselined on every change or fail for the
# wrong reason. Growth with row count is the actual defect.
class Api::V1::ListEndpointQueryCountsTest < ActionDispatch::IntegrationTest
  def count_queries(ignore: nil)
    count = 0
    subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") do |*, payload|
      next if payload[:name].to_s.match?(/SCHEMA|TRANSACTION/)
      next if ignore && payload[:name].to_s.match?(ignore)

      count += 1
    end
    yield
    count
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber)
  end

  test "the hangar issues the same number of queries for one vehicle as for many" do
    user = create(:user)
    sign_in user

    create(:vehicle, user:)
    get "/api/v1/hangar"
    assert_response :success
    for_one = count_queries { get "/api/v1/hangar" }

    create_list(:vehicle, 8, user:)
    for_many = count_queries { get "/api/v1/hangar" }

    assert_response :success
    assert_equal 9, response.parsed_body["items"].size
    assert_equal for_one, for_many,
      "hangar queries grew from #{for_one} to #{for_many} between 1 and 9 vehicles"
  end

  test "a hangar plan issues the same number of queries for one slot as for many" do
    Flipper.enable(:hangar_planner)
    user = create(:user)
    sign_in user
    plan = create(:hangar_plan, user:)

    add_slot = lambda do
      model = create(:model)
      candidate = create(:hangar_plan_candidate, slot: create(:hangar_plan_slot, hangar_plan: plan), model:)
      plan.acquisitions.create!(candidate:, start_kind: "owned", source_vehicle: create(:vehicle, user:, model:))
      create(:hangar_plan_melt, hangar_plan: plan, vehicle: create(:vehicle, user:))
    end

    add_slot.call
    get "/api/v1/hangar/plans/#{plan.id}"
    assert_response :success
    for_one = count_queries { get "/api/v1/hangar/plans/#{plan.id}" }

    4.times { add_slot.call }
    for_many = count_queries { get "/api/v1/hangar/plans/#{plan.id}" }

    assert_response :success
    assert_equal 5, response.parsed_body["slots"].size
    assert_equal for_one, for_many,
      "hangar plan queries grew from #{for_one} to #{for_many} between 1 and 5 slots"
  end

  test "the cart issues the same number of queries for one line as for many" do
    user = create(:user)
    sign_in user
    station = create(:location, kind: "station", system: create(:location, kind: "system"))
    shop = Shop.create!(name: "Casaba Outlet", location: station)
    terminal = create(:terminal, location: station)

    add_lines = lambda do
      equipment = create(:equipment)
      create(:item_price, item: equipment, price_type: "sell", time_range: nil, shop:)
      commodity = create(:commodity)
      create(:item_price, item: commodity, price_type: "sell", time_range: nil, terminal:)
      create(:cart_item, user:, item: equipment)
      create(:cart_item, user:, item: commodity)
    end

    add_lines.call
    get "/api/v1/cart"
    assert_response :success
    for_one = count_queries { get "/api/v1/cart" }

    4.times { add_lines.call }
    for_many = count_queries { get "/api/v1/cart" }

    assert_response :success
    assert_equal 10, response.parsed_body["items"].size
    assert_equal for_one, for_many,
      "cart queries grew from #{for_one} to #{for_many} between 2 and 10 lines"
  end

  # The blueprint row renders through `facts`, which is the build we are on or
  # the last one that described the recipe -- so the fallback build has to be
  # preloaded as well as the current one. Asked with `currentVersion=false`,
  # which is the request that returns rows rendered off it.
  test "the blueprints index issues the same number of queries for one recipe as for many" do
    # Holds the configured build, so the rows below are genuinely retired
    # rather than the newest thing there is.
    create(:blueprint)

    retired_recipe = lambda do
      blueprint = create(:blueprint, :without_build, version: nil)
      last = blueprint.builds.create!(environment: ScData::Source.environment, version: "0.0.1-live.1")
      create(:blueprint_source, build: last, alignment: "outlaw")
      create(:blueprint_cost_slot, build: last)
    end

    retired_recipe.call
    fallback = {q: {currentVersion: false}}

    get "/api/v1/blueprints", params: fallback
    assert_response :success
    for_one = count_queries { get "/api/v1/blueprints", params: fallback }

    8.times { retired_recipe.call }
    for_many = count_queries { get "/api/v1/blueprints", params: fallback }

    assert_response :success
    assert_equal 10, response.parsed_body["items"].size
    assert_equal for_one, for_many,
      "blueprint queries grew from #{for_one} to #{for_many} between 2 and 10 recipes"
  end

  # Each squadron's size is counted outside the cached fragment, so the roster
  # has to be preloaded or the list issues one count per squadron.
  test "the squadrons index issues the same number of queries for one squadron as for many" do
    admin = create(:user)
    fleet = create(:fleet, :with_squadrons, admins: [admin])
    sign_in admin

    squadron_with_members = lambda do
      squadron = create(:fleet_squadron, fleet:)
      2.times do
        create(:fleet_squadron_membership,
          fleet_squadron: squadron,
          fleet_membership: create(:fleet_membership, :accepted, fleet:))
      end
    end

    squadron_with_members.call
    path = "/api/v1/fleets/#{fleet.slug}/squadrons"

    get path
    assert_response :success
    for_one = count_queries { get path }

    8.times { squadron_with_members.call }
    for_many = count_queries { get path }

    assert_response :success
    assert_equal 9, response.parsed_body["items"].size
    assert_equal for_one, for_many,
      "squadron queries grew from #{for_one} to #{for_many} between 1 and 9 squadrons"
  end

  test "the models index issues the same number of queries for one ship as for many" do
    create(:model)
    get "/api/v1/models"
    assert_response :success
    for_one = count_queries { get "/api/v1/models" }

    create_list(:model, 8)
    for_many = count_queries { get "/api/v1/models" }

    assert_response :success
    assert_equal for_one, for_many,
      "models queries grew from #{for_one} to #{for_many} between 1 and 9 ships"
  end

  # Every slot reads its component through the build in force, and nested
  # shields are resolved to their ship through the parent slot, so both have to
  # be answered in bulk rather than per ship.
  test "the defenses index issues the same number of queries for one ship as for many" do
    armored_ship = lambda do
      model = create(:model)
      create(:hardpoint, parent: model, source: :game_files,
        component: create(:component, category: "armor", type_data: {"health" => 100.0}))
      parent = create(:hardpoint, parent: model, source: :game_files, component: create(:component, category: "cooler"))
      create(:hardpoint, parent:, source: :game_files,
        component: create(:component, category: "shieldgenerator", type_data: {"max_health" => 50.0}))
    end

    armored_ship.call
    get "/api/v1/models/defenses"
    assert_response :success
    for_one = count_queries { get "/api/v1/models/defenses" }

    8.times { armored_ship.call }
    for_many = count_queries { get "/api/v1/models/defenses" }

    assert_response :success
    assert_equal 9, response.parsed_body.size
    assert_equal for_one, for_many,
      "defenses queries grew from #{for_one} to #{for_many} between 1 and 9 ships"
  end

  # Every row renders the member partial: the user's avatar and connected
  # accounts, the fleet's verification, the role and the squadron badges.
  test "the fleet members index issues the same number of queries for one member as for many" do
    admin = create(:user)
    fleet = create(:fleet, :with_squadrons, admins: [admin])
    team = create(:fleet_squadron, fleet:, team: true)
    sign_in admin

    member_on_team = lambda do
      membership = create(:fleet_membership, :accepted, fleet:)
      create(:fleet_squadron_membership, fleet_squadron: team, fleet_membership: membership)
    end

    path = "/api/v1/fleets/#{fleet.slug}/members"

    member_on_team.call
    get path
    assert_response :success
    for_one = count_queries { get path }

    8.times { member_on_team.call }
    for_many = count_queries { get path }

    assert_response :success
    assert_equal 10, response.parsed_body["items"].size
    assert_equal for_one, for_many,
      "fleet members queries grew from #{for_one} to #{for_many} between 1 and 9 members"
  end

  test "the squadron members index issues the same number of queries for one member as for many" do
    admin = create(:user)
    fleet = create(:fleet, :with_squadrons, admins: [admin])
    squadron = create(:fleet_squadron, fleet:)
    sign_in admin

    member_in_squadron = lambda do
      membership = create(:fleet_membership, :accepted, fleet:)
      create(:fleet_squadron_membership, fleet_squadron: squadron, fleet_membership: membership)
    end

    path = "/api/v1/fleets/#{fleet.slug}/squadrons/#{squadron.slug}/members"

    member_in_squadron.call
    get path
    assert_response :success
    for_one = count_queries { get path }

    8.times { member_in_squadron.call }
    for_many = count_queries { get path }

    assert_response :success
    assert_equal 9, response.parsed_body["items"].size
    assert_equal for_one, for_many,
      "squadron members queries grew from #{for_one} to #{for_many} between 1 and 9 members"
  end

  # Every request renders the member who asked, squadron badges included.
  test "the squadron requests index issues the same number of queries for one request as for many" do
    admin = create(:user)
    fleet = create(:fleet, :with_squadrons, admins: [admin])
    squadron = create(:fleet_squadron, fleet:)
    team = create(:fleet_squadron, fleet:, team: true)
    sign_in admin

    request_with_team = lambda do
      membership = create(:fleet_membership, :accepted, fleet:)
      create(:fleet_squadron_membership, fleet_squadron: team, fleet_membership: membership)
      create(:fleet_squadron_request, fleet_squadron: squadron, fleet_membership: membership)
    end

    path = "/api/v1/fleets/#{fleet.slug}/squadrons/#{squadron.slug}/requests"

    request_with_team.call
    get path
    assert_response :success
    for_one = count_queries { get path }

    8.times { request_with_team.call }
    for_many = count_queries { get path }

    assert_response :success
    assert_equal 9, response.parsed_body.size
    assert_equal for_one, for_many,
      "squadron requests queries grew from #{for_one} to #{for_many} between 1 and 9 requests"
  end

  # Each slot nests its own ports and those of the part sitting in it, a few
  # levels deep on a turret.
  test "a ship's hardpoints issue the same number of queries for one turret as for many" do
    model = create(:model)

    add_turret = lambda do
      turret = create(:hardpoint, parent: model, source: :game_files, component: create(:component))
      gun = create(:component, manufacturer: create(:manufacturer))
      create(:hardpoint, parent: turret, source: :game_files, component: gun)
      create(:hardpoint, parent: gun, source: :game_files, component: create(:component))
      create(:item_price, item: gun, price_type: :sell, price: 100, location: "Admin - Area18")
    end

    path = "/api/v1/models/#{model.slug}/hardpoints"

    add_turret.call
    get path
    assert_response :success
    for_one = count_queries { get path }

    4.times { add_turret.call }
    for_many = count_queries { get path }

    assert_response :success
    assert_equal 5, response.parsed_body.size
    assert_equal for_one, for_many,
      "hardpoint queries grew from #{for_one} to #{for_many} between 1 and 5 turrets"
  end

  test "a ship's modules issue the same number of queries for one turret as for many" do
    model = create(:model)
    cargo = create(:model_module)
    create(:module_hardpoint, model:, model_module: cargo)

    add_turret = lambda do
      turret = create(:hardpoint, parent: cargo, source: :game_files, component: create(:component))
      create(:hardpoint, parent: turret, source: :game_files, component: create(:component, manufacturer: create(:manufacturer)))
    end

    path = "/api/v1/models/#{model.slug}/modules"
    # Each slot's fragment key checks the component prices, and the key is built
    # even with caching off; a request's query cache answers all but the first.
    price_key = /\AItemPrice Pluck\z/

    add_turret.call
    get path
    assert_response :success
    for_one = count_queries(ignore: price_key) { get path }

    4.times { add_turret.call }
    for_many = count_queries(ignore: price_key) { get path }

    assert_response :success
    assert_equal 5, response.parsed_body["items"].sole["hardpoints"].size
    assert_equal for_one, for_many,
      "module queries grew from #{for_one} to #{for_many} between 1 and 5 turrets"
  end
end
