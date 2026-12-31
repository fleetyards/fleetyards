# frozen_string_literal: true

# Tells a client that a marker it may see has changed, and nothing about it: the
# API decides who sees what. Not a message of SquadStatusChannel, whose clients
# take one they don't know for somebody leaving.
class MarkersChannel < ApplicationCable::Channel
  accepts_oauth_scope "game:markers"

  # How soon a squad or fleet joined or left after subscribing is noticed, and a revoked
  # token.
  CHECK_INTERVAL = 30

  periodically :check, every: CHECK_INTERVAL

  class << self
    def announce(user_ids: [], squad_codes: [], fleet_ids: [])
      streams = [
        *user_ids.map { |id| user_stream(id) },
        *squad_codes.map { |code| squad_stream(code) },
        *fleet_ids.map { |id| fleet_stream(id) }
      ]
      streams.each { |stream| ActionCable.server.broadcast(stream, {type: "changed"}) }
    end

    def streams_for(user)
      code = Squad.current_code(user.id)
      fleet_ids = Marker.fleets_of(user).ids

      [user_stream(user.id), (squad_stream(code) if code), *fleet_ids.map { |id| fleet_stream(id) }].compact
    end

    private def user_stream(user_id)
      "markers:user:#{user_id}"
    end

    private def squad_stream(code)
      "markers:squad:#{code}"
    end

    private def fleet_stream(fleet_id)
      "markers:fleet:#{fleet_id}"
    end
  end

  def subscribed
    return reject if current_user.blank?

    @following = []
    follow
  end

  def unsubscribed
    stop_all_streams
  end

  private def check
    token = oauth_token
    if token && !Oauth::AccessToken.find_by(id: token.id)&.accessible?
      connection.close(reason: ActionCable::INTERNAL[:disconnect_reasons][:unauthorized], reconnect: true)
    elsif follow
      transmit({type: "changed"})
    end
  end

  # Whether the streams are different ones now.
  private def follow
    streams = self.class.streams_for(current_user)
    return false if streams.sort == @following.sort

    (@following - streams).each { |stream| stop_stream_from(stream) }
    (streams - @following).each { |stream| stream_from(stream) }
    @following = streams
    true
  end
end
