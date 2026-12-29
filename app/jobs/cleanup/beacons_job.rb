# frozen_string_literal: true

module Cleanup
  # A beacon says where somebody was, which is nobody's business a day later.
  class BeaconsJob < BaseJob
    def perform
      old = Beacon.where(expires_at: ..Beacon::KEPT_FOR.ago)
      BeaconResponse.where(beacon: old).delete_all
      BeaconFleet.where(beacon: old).delete_all
      old.delete_all
    end
  end
end
