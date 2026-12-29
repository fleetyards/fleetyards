# frozen_string_literal: true

module ApplicationCable
  class Connection < ActionCable::Connection::Base
    identified_by :current_user, :current_admin_user, :oauth_token

    # This connection's own handle in the presence set. Presence is per
    # connection rather than per user, and the handle is minted here rather
    # than taken from the client: nothing the browser sends can be trusted to
    # name a connection it does not own.
    attr_reader :presence_token

    def connect
      if bearer_token?
        self.oauth_token = find_verified_token
        self.current_user = User.find_by(id: oauth_token.resource_owner_id) || reject_unauthorized_connection
      else
        self.current_user = find_verified_user
        self.current_admin_user = find_verified_admin_user
      end

      @presence_token = SecureRandom.uuid

      start_presence
    end

    # Only fires on a graceful close. A killed worker, a replaced container, a
    # laptop lid — none of them run this, which is why the connection's score
    # expires on its own rather than waiting to be removed.
    def disconnect
      stop_presence
    end

    # Native clients such as the overlay have no session, only an access
    # token. It is read from the handshake header alone: a query parameter
    # would put the token in every access log. A bearer header makes the whole
    # connection a token connection, even beside a session cookie, so it gets
    # only what the token's scopes allow.
    private def bearer_token?
      request.authorization.to_s.match?(/\ABearer /i)
    end

    private def find_verified_token
      token = Doorkeeper::OAuth::Token.authenticate(request, :from_bearer_authorization)
      reject_unauthorized_connection unless token&.accessible?

      token
    end

    protected def find_verified_user
      env["warden"].user(:user)
    end

    protected def find_verified_admin_user
      env["warden"].user(:admin_user)
    end

    # Announced from here rather than from a reconcile pass, because green has
    # to arrive within seconds of the app opening. The fan-out itself goes to
    # Sidekiq: it reads every fleet and friendship the user holds, and the cable
    # thread is the wrong place for that.
    # A token counts only when its user agreed to share being in game; any
    # other app holding a token must not mark them online.
    private def start_presence
      return unless counts_as_present?
      return unless UserPresence.connect(current_user.id, presence_token)

      begin
        ::Presence::BroadcastTransitionJob.perform_async(current_user.id)
      rescue
        # The announcement is already committed, so nothing would emit this
        # again. Putting it back leaves it to the next sweep.
        UserPresence.revert(current_user.id, true)
        raise
      end
    rescue => e
      Appsignal.report_error(e)
    end

    # A client that only listens, as the overlay does for beacons, says so: being
    # reachable is not something its user agreed to show.
    private def counts_as_present?
      return false if current_user.blank?
      return true if oauth_token.nil?

      oauth_token.includes_scope?("game:live") && request.headers["X-Fleetyards-Presence"] != "off"
    end

    # The connection is scored down to its grace tail rather than removed, so a
    # reload — a disconnect followed by a connect a second later — never leaves
    # a gap for anybody to see. The check runs once that tail has run out.
    private def stop_presence
      return unless counts_as_present?

      UserPresence.disconnect(current_user.id, presence_token)

      ::Presence::OfflineCheckJob.perform_in(UserPresence::GRACE + 5, current_user.id)
    rescue => e
      Appsignal.report_error(e)
    end
  end
end
