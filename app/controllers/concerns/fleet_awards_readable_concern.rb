# frozen_string_literal: true

# Whether the reader sees a fleet's awards on its member rows, asked once per
# fleet a request renders. The rows are cached for every reader alike, so the
# awards are rendered outside the fragment and this decides whether they are.
module FleetAwardsReadableConcern
  extend ActiveSupport::Concern

  included do
    helper FleetAwardsHelper
  end

  def fleet_awards_readable_in?(fleet)
    @fleet_awards_readable ||= {}

    return @fleet_awards_readable[fleet.id] if @fleet_awards_readable.key?(fleet.id)

    @fleet_awards_readable[fleet.id] = feature_enabled?("fleet_awards", fleet) &&
      (current_resource_owner&.fleet_memberships&.kept&.accepted&.exists?(fleet_id: fleet.id) || false)
  end
end
