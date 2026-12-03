# frozen_string_literal: true

module FleetAwardsHelper
  # A payload rendered from a model -- every cable broadcast -- has nobody to
  # ask, so it leaves the awards out and the client reads the roster again.
  def fleet_awards_readable_in?(fleet)
    return false unless controller.respond_to?(:fleet_awards_readable_in?)

    controller.fleet_awards_readable_in?(fleet)
  end
end
