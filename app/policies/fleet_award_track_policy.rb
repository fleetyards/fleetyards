# frozen_string_literal: true

class FleetAwardTrackPolicy < FleetBasePolicy
  def index?
    accepted_fleet_membership.present?
  end

  def create?
    manage?
  end

  alias_rule :update?, :destroy?, :move?, to: :create?

  def manage?
    accepted_fleet_membership&.has_access?(FleetAward::MANAGE_PRIVILEGES) || false
  end

  params_filter do |params|
    params.permit(:name)
  end
end
