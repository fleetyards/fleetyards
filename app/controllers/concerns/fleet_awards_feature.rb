# frozen_string_literal: true

module FleetAwardsFeature
  extend ActiveSupport::Concern

  private def check_fleet_awards_feature
    return if feature_enabled?("fleet_awards", @fleet)

    render json: {code: "forbidden", message: "This feature is not available"}, status: :forbidden
  end
end
