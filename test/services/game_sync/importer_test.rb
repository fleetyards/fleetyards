# frozen_string_literal: true

require "test_helper"

module GameSync
  class ImporterTest < ActiveSupport::TestCase
    setup do
      @user = create(:user)
      @model = create(:model, sc_key: "drak_cutlass_black")
      @vehicle = create(:vehicle, user: @user, model: @model)
      @lorville = create(:location, name: "Lorville", kind: "city")
    end

    def session(**overrides)
      {
        id: SecureRandom.uuid,
        class_name: "DRAK_Cutlass_Black",
        crew_role: "pilot",
        started_at: "2026-12-04T18:00:00Z",
        ended_at: "2026-12-04T19:38:00Z",
        start_location: {id: "a", display_name: "Lorville"},
        end_location: {id: "b", display_name: "Port Tressler"}
      }.merge(overrides)
    end

    def import(sessions = [], channel: "live", **options)
      Importer.new(user: @user, channel:, game_version: "5.0.203", **options.slice(:wallet_allowed, :contract_allowed))
        .call(sessions:, **options.except(:wallet_allowed, :contract_allowed))
    end

    test "logs a session into the only hangar ship of that model as a private entry" do
      data = session
      result = import([data]).sessions.first

      assert_equal "logged", result.outcome
      assert_equal @vehicle.id, result.vehicle_id

      entry = VehicleLogEntry.find(result.log_entry_id)

      assert_predicate entry, :source_game_sync?
      assert_predicate entry, :channel_live?
      assert_not entry.public?
      assert_equal data[:id], entry.external_id
      assert_equal Time.zone.parse("2026-12-04T19:38:00Z"), entry.logged_at
      assert_equal "Flight: Lorville → Port Tressler, 1 h 38 min", entry.title
      assert_equal "5.0.203", entry.data["game_version"]
    end

    test "a resent session is logged once" do
      data = session

      first = import([data]).sessions.first

      assert_no_difference -> { VehicleLogEntry.count } do
        again = import([data]).sessions.first

        assert_equal "logged", again.outcome
        assert_equal first.log_entry_id, again.log_entry_id
      end
    end

    test "asks which ship when the hangar holds several of the model" do
      second = create(:vehicle, user: @user, model: @model)

      result = import([session]).sessions.first

      assert_equal "ambiguous", result.outcome
      assert_equal [@vehicle.id, second.id].sort, result.vehicle_ids.sort
    end

    test "names the ships to pick from so that no two read the same" do
      @vehicle.update!(name: nil, serial: nil)
      create(:vehicle, user: @user, model: @model, name: "Valkyrie")
      create(:vehicle, user: @user, model: @model, name: nil, serial: nil)

      names = import([session]).sessions.first.candidate_names

      assert_equal [
        "#{@model.name} (1)",
        %(#{@model.name} "Valkyrie"),
        "#{@model.name} (2)"
      ], names
    end

    test "reads a channel in any case, as the game's folders are written" do
      result = import([session(channel: "LIVE"), session(channel: "EPTU")]).sessions

      assert_equal %w[live eptu], result.map { |entry| VehicleLogEntry.find(entry.log_entry_id).channel }
    end

    test "logs into the ship the player picked" do
      second = create(:vehicle, user: @user, model: @model)

      result = import([session(vehicle_id: second.id)]).sessions.first

      assert_equal "logged", result.outcome
      assert_equal second.id, result.vehicle_id
    end

    test "never logs into another player's ship" do
      stranger = create(:vehicle, model: @model)
      create(:vehicle, user: @user, model: @model)

      result = import([session(vehicle_id: stranger.id)]).sessions.first

      assert_equal "ambiguous", result.outcome
      assert_not_includes result.vehicle_ids, stranger.id
    end

    test "suggests a ship the hangar does not hold, and says when it is held as a loaner" do
      other = create(:model, sc_key: "rsi_aurora_mr")

      result = import([session(class_name: "RSI_Aurora_MR")]).sessions.first

      assert_equal "not_in_hangar", result.outcome
      assert_equal other.id, result.model_id
      assert_not result.held_as_loaner

      create(:vehicle, :loaner, user: @user, model: other)

      assert import([session(class_name: "RSI_Aurora_MR")]).sessions.first.held_as_loaner
    end

    test "wishlist ships are not the hangar" do
      @vehicle.update!(wanted: true)

      assert_equal "not_in_hangar", import([session]).sessions.first.outcome
    end

    test "reports a class name no model is known for" do
      assert_equal "unmatched", import([session(class_name: "XNAA_SanTokYai")]).sessions.first.outcome
    end

    test "refuses a session whose id is not a UUID without touching the owner's entries" do
      create(:vehicle_log_entry, vehicle: @vehicle)

      assert_no_difference -> { VehicleLogEntry.count } do
        assert_equal "invalid", import([session(id: "not-a-uuid")]).sessions.first.outcome
      end
    end

    test "sets where the ship was left on a live session" do
      import([session(left_at: {id: "x", display_name: "Lorville", hierarchy: []})])

      @vehicle.reload

      assert_equal @lorville.id, @vehicle.location_id
      assert_equal "Lorville", @vehicle.location
      assert_equal Time.zone.parse("2026-12-04T19:38:00Z"), @vehicle.location_synced_at
    end

    test "a ship whose place is not given was left where the flight ended" do
      import([session(end_location: {id: "x", display_name: "Lorville"})])

      assert_equal @lorville.id, @vehicle.reload.location_id
    end

    test "a session goes by its own channel and game version before the batch's" do
      ptu, live = import([
        session(channel: "ptu", game_version: "5.0.205", end_location: {id: "x", display_name: "Lorville"}),
        session
      ]).sessions.map { |result| VehicleLogEntry.find(result.log_entry_id) }

      assert_predicate ptu, :channel_ptu?
      assert_equal "5.0.205", ptu.data["game_version"]
      assert_not ptu.data.key?("channel")
      assert_predicate live, :channel_live?
      assert_equal "5.0.203", live.data["game_version"]
      assert_nil @vehicle.reload.location_id
    end

    test "a channel nobody knows here is a test build and moves nothing" do
      ["tech-preview", ""].each do |channel|
        result = import([session(channel:, end_location: {id: "x", display_name: "Lorville"})]).sessions.first

        assert_predicate VehicleLogEntry.find(result.log_entry_id), :channel_ptu?
      end

      assert_nil @vehicle.reload.location_id
      assert_nil @user.reload.game_state
    end

    test "a session without any channel is invalid rather than taken for live" do
      assert_no_difference -> { VehicleLogEntry.count } do
        assert_equal "invalid", import([session], channel: nil).sessions.first.outcome
      end
    end

    test "a test build session leaves the live ship's location alone but is logged" do
      result = import([session(left_at: {id: "x", display_name: "Lorville"})], channel: "ptu").sessions.first

      assert_equal "logged", result.outcome
      assert_predicate VehicleLogEntry.find(result.log_entry_id), :channel_ptu?
      assert_nil @vehicle.reload.location_id
    end

    test "an older session does not move the ship back" do
      port = create(:location, name: "Port Tressler", kind: "station")
      import([session(left_at: {id: "p", display_name: "Port Tressler"})])
      import([session(ended_at: "2026-12-04T10:00:00Z", left_at: {id: "l", display_name: "Lorville"})])

      assert_equal port.id, @vehicle.reload.location_id
    end

    test "returns the levels of a left-at place it could not resolve" do
      result = import([session(end_location: nil, left_at: {id: "h4", display_name: "Hangar 04", hierarchy: [{id: "l", display_name: "Lorville"}]})])

      assert_equal [{id: "h4", display_name: "Hangar 04"}], result.unmatched_locations
    end

    test "remembers where the player's latest live flight ended" do
      port = create(:location, name: "Port Tressler", kind: "station")
      import([session])

      assert_equal port.id, @user.reload.game_state.last_location_id
      assert_equal Time.zone.parse("2026-12-04T19:38:00Z"), @user.game_state.last_location_at
    end

    test "falls back to where the ship was left when the flight names no end" do
      import([session(end_location: nil, left_at: {id: "l", display_name: "Lorville"})])

      assert_equal @lorville.id, @user.reload.game_state.last_location_id
    end

    test "an older flight, a test build or an open flight does not move the player" do
      create(:location, name: "Port Tressler", kind: "station")
      import([session(end_location: {id: "l", display_name: "Lorville"})])
      import([session(ended_at: "2026-12-04T10:00:00Z")])
      import([session(ended_at: "2026-12-04T23:00:00Z")], channel: "ptu")
      import([session(ended_at: nil)])

      assert_equal @lorville.id, @user.reload.game_state.last_location_id
    end

    test "a flight in a ship that is not in the hangar still moves the player" do
      result = import([session(class_name: "XNAA_SanTokYai", end_location: {id: "l", display_name: "Lorville"})])

      assert_equal "unmatched", result.sessions.first.outcome
      assert_equal @lorville.id, @user.reload.game_state.last_location_id
    end

    test "returns the levels of an end place it could not resolve" do
      result = import([session(end_location: {id: "h4", display_name: "Hangar 04", hierarchy: [{id: "l", display_name: "Lorville"}]})])

      assert_equal @lorville.id, @user.reload.game_state.last_location_id
      assert_equal [{id: "h4", display_name: "Hangar 04"}], result.unmatched_locations
    end

    test "stores the wallet only when the token allows it, and never an older one" do
      assert_not import(wallet: {uec_balance: 10, at: "2026-12-04T12:00:00Z"}).wallet_stored
      assert_nil @user.reload.game_state

      assert import(wallet: {uec_balance: 500, at: "2026-12-04T12:00:00Z"}, wallet_allowed: true).wallet_stored
      import(wallet: {uec_balance: 100, at: "2026-12-04T11:00:00Z"}, wallet_allowed: true)

      assert_equal 500, @user.reload.game_state.uec_balance
    end

    test "stores the tracked contract and clears it when the player tracks none" do
      contract = {contract_id: "c1", title: "Deliver cargo", objectives_completed: 1, objectives_total: 3, at: "2026-12-04T12:00:00Z"}

      assert import(contract:, contract_given: true, contract_allowed: true).contract_stored
      assert_equal "Deliver cargo", @user.reload.game_state.contract["title"]
      assert_not @user.game_state.contract.key?("at")

      import(contract: nil, contract_given: true, contract_allowed: true)

      assert_nil @user.reload.game_state.contract
    end

    test "leaves the contract alone when the batch does not mention it" do
      create(:user_game_state, user: @user, contract: {"title" => "Keep me"}, contract_at: 1.hour.ago)

      assert_not import(contract_allowed: true).contract_stored
      assert_equal "Keep me", @user.reload.game_state.contract["title"]
    end

    test "falls back to the only ship left when the picked one is gone" do
      result = import([session(vehicle_id: SecureRandom.uuid)]).sessions.first

      assert_equal "logged", result.outcome
      assert_equal @vehicle.id, result.vehicle_id
    end

    test "logs a session whose places make the title too long, shortening it" do
      long = "Outpost #{"X" * 200}"
      result = import([session(start_location: {display_name: long}, end_location: {display_name: "#{long} B"})]).sessions.first

      assert_equal "logged", result.outcome
      assert_equal 255, VehicleLogEntry.find(result.log_entry_id).title.length
    end

    test "a late session does not overwrite a location the owner typed after it" do
      @vehicle.update!(location: "Area18")

      import([session(ended_at: 1.hour.ago.iso8601, left_at: {id: "l", display_name: "Lorville"})])

      assert_equal "Area18", @vehicle.reload.location
    end

    test "a session newer than the owner's typed location moves the ship" do
      @vehicle.update!(location: "Area18")
      @vehicle.update_column(:updated_at, 2.hours.ago)

      import([session(ended_at: 1.hour.ago.iso8601, left_at: {id: "l", display_name: "Lorville"})])

      assert_equal @lorville.id, @vehicle.reload.location_id
    end

    test "a session without an end leaves the location alone" do
      import([session(ended_at: nil, left_at: {id: "l", display_name: "Lorville"})])

      assert_nil @vehicle.reload.location_id
    end

    test "stores the wallet when another batch created the game state meanwhile" do
      importer = Importer.new(user: @user, channel: "live", wallet_allowed: true)
      @user.game_state
      create(:user_game_state, user: @user, uec_balance: 1, uec_balance_at: 1.day.ago)

      assert importer.call(wallet: {uec_balance: 500, at: Time.current.iso8601}).wallet_stored
      assert_equal 500, @user.reload.game_state.uec_balance
    end
  end
end
