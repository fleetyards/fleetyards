# frozen_string_literal: true

# Live vitals inside one squad: each member publishes their own status about
# once a second and receives everybody's. Joining and leaving go through the
# REST API; this channel only carries the stream.
class SquadStatusChannel < ApplicationCable::Channel
  accepts_oauth_scope "game:live"

  # Access tokens last two hours and a socket can outlive that, so a token is
  # asked again on a timer. Revoking the overlay ends its sharing within one
  # check.
  TOKEN_CHECK_INTERVAL = 30

  periodically :check_access, every: TOKEN_CHECK_INTERVAL
  periodically :heartbeat, every: UserPresence::HEARTBEAT_INTERVAL

  def subscribed
    @squad = Squad.find(params[:code])
    return reject if current_user.blank? || @squad.nil? || !@squad.member?(current_user.id)

    stream_from @squad.stream, coder: ActiveSupport::JSON do |message|
      relay(message)
    end
  end

  def unsubscribed
    stop_all_streams
  end

  # Anything over the limits is dropped without an answer: a client sending
  # four times a second has nothing useful to do with an error.
  def publish(data)
    return if @squad.nil? || data.to_json.bytesize > SquadStatus::MAX_BYTES
    return unless @squad.member?(current_user.id)
    return unless Squad.publish_allowed?(current_user.id)

    status = SquadStatus.sanitize(data["status"])
    return if status.nil?

    @squad.publish_status(current_user.id, user_payload, status)
  end

  # Leaving goes through the REST API, so the subscription that is still open
  # stops itself when it relays its own user's `left`.
  private def relay(message)
    transmit(message)

    stop_stream_from(@squad.stream) if message["type"] == "left" && message.dig("user", "id") == current_user.id
  end

  private def check_access
    token = oauth_token
    if token && !token.reload.accessible?
      connection.close(reason: ActionCable::INTERNAL[:disconnect_reasons][:unauthorized], reconnect: true)
    elsif @squad && !@squad.member?(current_user.id)
      stop_all_streams
    end
  end

  # A token connection never subscribes to UserPresenceChannel, which is what
  # keeps a browser's presence alive.
  private def heartbeat
    return if oauth_token.nil?

    UserPresence.heartbeat(current_user.id, connection.presence_token)
  end

  private def user_payload
    @user_payload ||= Squad.user_payload(current_user)
  end
end
