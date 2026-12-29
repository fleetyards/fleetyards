# frozen_string_literal: true

# Tells a client that a beacon it may see has changed, and nothing about it: the
# API decides who sees what, so a stream left open a little too long gives
# nothing away.
class BeaconsChannel < ApplicationCable::Channel
  accepts_oauth_scope "game:beacons"

  # How soon a squad or fleet joined or left after subscribing is noticed, and
  # a revoked token.
  CHECK_INTERVAL = 30

  periodically :check, every: CHECK_INTERVAL

  class << self
    def announce(beacon)
      streams = beacon.told_fleet_ids.map { |id| fleet_stream(id) }
      streams << squad_stream(beacon.squad_code) if beacon.squad_code
      streams << user_stream(beacon.user_id)
      streams.concat(beacon.user.friends.ids.map { |id| user_stream(id) }) if beacon.friends?
      broadcast(streams, beacon.id)
    end

    # That these users may see others than before.
    def tell(user_ids)
      broadcast(user_ids.map { |id| user_stream(id) }, nil)
    end

    def streams_for(user)
      code = Squad.current_code(user.id)
      fleet_ids = Beacon.fleets_of(user).ids

      [user_stream(user.id), (squad_stream(code) if code), *fleet_ids.map { |id| fleet_stream(id) }].compact
    end

    def user_stream(user_id)
      "beacons:user:#{user_id}"
    end

    private def broadcast(streams, id)
      streams.each { |stream| ActionCable.server.broadcast(stream, {type: "changed", id:}) }
    end

    private def squad_stream(code)
      "beacons:squad:#{code}"
    end

    private def fleet_stream(fleet_id)
      "beacons:fleet:#{fleet_id}"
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
      transmit({type: "changed", id: nil})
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
