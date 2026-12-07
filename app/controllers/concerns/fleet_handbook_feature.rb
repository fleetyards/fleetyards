# frozen_string_literal: true

module FleetHandbookFeature
  extend ActiveSupport::Concern

  private def check_fleet_handbook_feature
    return if feature_enabled?("fleet_handbook", @fleet)

    render json: {code: "forbidden", message: "This feature is not available"}, status: :forbidden
  end
end
