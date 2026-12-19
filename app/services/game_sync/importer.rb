# frozen_string_literal: true

module GameSync
  # Writes one batch from the overlay: each flight session into the log of the
  # hangar ship it was flown in, where the ship was left, and -- where the token
  # allows it -- the aUEC balance and the tracked contract.
  #
  # Every write is idempotent: the overlay resends from an offline queue, so a
  # session already logged answers as logged, and a wallet or contract older
  # than the one stored is ignored.
  class Importer
    OUTCOMES = %w[logged ambiguous not_in_hangar unmatched invalid].freeze
    UUID_FORMAT = /\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/

    # `vehicles` are the ships to pick from, on an ambiguous result.
    SessionResult = Data.define(:id, :outcome, :vehicle_id, :log_entry_id, :vehicles, :model, :held_as_loaner) do
      def initialize(id:, outcome:, vehicle_id: nil, log_entry_id: nil, vehicles: nil, model: nil, held_as_loaner: nil)
        super
      end

      def vehicle_ids = vehicles&.map(&:id)

      def model_id = model&.id

      # What tells the ships to pick from apart: the owner's name for it or
      # its serial. Ships that still read the same are numbered in the order they
      # were added.
      def candidate_names
        names = Array(vehicles).map do |vehicle|
          label = vehicle.name.presence || vehicle.serial.presence
          label ? "#{model.name} \"#{label}\"" : model.name
        end
        counts = names.tally
        seen = Hash.new(0)

        names.map { |name| (counts[name] > 1) ? "#{name} (#{seen[name] += 1})" : name }
      end
    end

    Result = Data.define(:sessions, :unmatched_locations, :wallet_stored, :contract_stored)

    # `channel` and `game_version` are the batch's; a session that names its own
    # goes by that, since an offline queue can hold flights of several builds.
    def initialize(user:, channel: nil, game_version: nil, client: nil, wallet_allowed: false, contract_allowed: false)
      @user = user
      @channel = channel
      @game_version = game_version
      @client = client
      @wallet_allowed = wallet_allowed
      @contract_allowed = contract_allowed
      @unmatched_locations = []
    end

    # `contract: nil` with `contract_given: true` means the player tracks no
    # contract any more; a batch without the key leaves the stored one alone.
    def call(sessions: [], wallet: nil, contract: nil, contract_given: false)
      results = Array.wrap(sessions).map { |session| import_session(session.to_h.with_indifferent_access) }

      Result.new(
        sessions: results,
        unmatched_locations: @unmatched_locations.uniq,
        wallet_stored: store_wallet(wallet),
        contract_stored: store_contract(contract, contract_given)
      )
    end

    # An id that is not a UUID would be cast to nil, and the lookup for an
    # already logged session would then find the owner's own entries.
    private def import_session(session)
      return SessionResult.new(id: session[:id], outcome: "invalid") unless UUID_FORMAT.match?(session[:id].to_s)
      return SessionResult.new(id: session[:id], outcome: "invalid") if channel_of(session).nil?

      # Whatever ship it was flown in: a rental or a crewmate's ship still says
      # where the player got out.
      update_last_location(session)

      model = matcher.match(session[:class_name])
      return SessionResult.new(id: session[:id], outcome: "unmatched") if model.nil?

      existing = existing_entry(session[:id])
      return logged(session, existing) if existing

      candidates = @user.vehicles.purchased.where(model:, loaner: false).order(:created_at).to_a
      vehicle = pick(candidates, session[:vehicle_id])

      if vehicle
        log(session, vehicle)
      elsif candidates.empty?
        SessionResult.new(
          id: session[:id], outcome: "not_in_hangar", model:,
          held_as_loaner: @user.vehicles.purchased.exists?(model:, loaner: true)
        )
      else
        SessionResult.new(id: session[:id], outcome: "ambiguous", model:, vehicles: candidates)
      end
    rescue ActiveRecord::RecordInvalid, ArgumentError
      SessionResult.new(id: session[:id], outcome: "invalid")
    end

    # The client names the folder the game runs from. One that is not known here
    # is a test build: guessing live would move the player's ships.
    private def channel_of(session)
      channel = session[:channel].nil? ? @channel : session[:channel]
      return if channel.nil?

      channel = channel.to_s.strip.downcase
      VehicleLogEntry::CHANNELS.include?(channel) ? channel : "ptu"
    end

    # A pick that no longer names a candidate -- the ship was removed since --
    # does not keep the session waiting when only one is left.
    private def pick(candidates, vehicle_id)
      picked = candidates.find { |vehicle| vehicle.id == vehicle_id } if vehicle_id.present?

      picked || (candidates.first if candidates.one?)
    end

    private def log(session, vehicle)
      entry = vehicle.log_entries.create!(
        source: "game_sync",
        external_id: session[:id],
        channel: channel_of(session),
        public: false,
        logged_at: time(session[:ended_at]) || time(session[:started_at]) || Time.current,
        title: I18n.with_locale(:en) { SessionTitle.new(session).to_s }.truncate(255),
        data: session_data(session)
      )

      update_location(vehicle, session)

      logged(session, entry)
    rescue ActiveRecord::RecordNotUnique
      logged(session, existing_entry(session[:id]))
    end

    private def logged(session, entry)
      SessionResult.new(id: session[:id], outcome: "logged", vehicle_id: entry.vehicle_id, log_entry_id: entry.id)
    end

    private def existing_entry(external_id)
      VehicleLogEntry.joins(:vehicle).find_by(vehicles: {user_id: @user.id}, external_id:)
    end

    # A test build keeps its own hangar, so only live says where a ship sits.
    # A session older than the location already there does not move it back:
    # older than the last synced one, or older than the owner's last edit of a
    # location they typed. A session without an end has no time to compare.
    # Without a place of its own the ship was left where the flight ended.
    private def update_location(vehicle, session)
      place = session[:left_at].presence || session[:end_location].presence
      return if channel_of(session) != "live" || place.nil?

      result = resolver.resolve(place)
      @unmatched_locations.concat(result.unmatched.map { |node| node.slice(:id, :display_name) })
      return if result.location.nil?

      left_at = time(session[:ended_at])
      return if left_at.nil? || newer_location?(vehicle, left_at)

      vehicle.update(location: result.location.name, location_id: result.location.id, location_synced_at: left_at)
    end

    # Where the player last got out, for the owner's starmap: the end of their
    # latest live flight. Compared and written in one statement, since two
    # batches of one player can arrive together.
    private def update_last_location(session)
      node = session[:end_location].presence || session[:left_at].presence
      ended_at = time(session[:ended_at])
      return if channel_of(session) != "live" || node.blank? || ended_at.nil?

      result = resolver.resolve(node)
      @unmatched_locations.concat(result.unmatched.map { |unmatched| unmatched.slice(:id, :display_name) })
      return if result.location.nil?

      UserGameState.where(id: game_state.id)
        .where("last_location_at IS NULL OR last_location_at <= ?", ended_at)
        .update_all(last_location_id: result.location.id, last_location_at: ended_at, updated_at: Time.current)
    end

    private def newer_location?(vehicle, left_at)
      if vehicle.location_synced_at
        vehicle.location_synced_at > left_at
      else
        vehicle.location.present? && vehicle.updated_at > left_at
      end
    end

    private def store_wallet(wallet)
      return false if !@wallet_allowed || wallet.blank?

      wallet = wallet.to_h.with_indifferent_access
      at = time(wallet[:at]) || Time.current
      return true if game_state.uec_balance_at && game_state.uec_balance_at > at

      game_state.update!(uec_balance: wallet[:uec_balance], uec_balance_at: at)
    end

    private def store_contract(contract, given)
      return false if !@contract_allowed || !given

      contract = contract&.to_h&.with_indifferent_access
      at = time(contract&.dig(:at)) || Time.current
      return true if game_state.contract_at && game_state.contract_at > at

      game_state.update!(contract: contract&.slice(*UserGameState::CONTRACT_KEYS), contract_at: at)
    end

    private def game_state
      # Two batches of one player can arrive together; the row is unique per
      # user, so the second one finds the first one's row.
      @game_state ||= @user.game_state || UserGameState.create_or_find_by!(user: @user)
    end

    private def session_data(session)
      session.except(:id, :vehicle_id, :channel)
        .merge(game_version: session[:game_version].presence || @game_version, client: @client)
        .compact
    end

    private def time(value)
      Time.zone.parse(value.to_s) if value.present?
    end

    private def matcher
      @matcher ||= ModelMatcher.new
    end

    private def resolver
      @resolver ||= LocationResolver.new
    end
  end
end
