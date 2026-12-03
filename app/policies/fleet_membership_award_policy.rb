# frozen_string_literal: true

# A member's awards are shown on the roster, so every member sees them; giving
# and taking them away is for whoever defines the fleet's awards.
class FleetMembershipAwardPolicy < FleetBasePolicy
  def index?
    accepted_fleet_membership.present?
  end

  def create?
    accepted_fleet_membership&.has_access?(FleetAward::MANAGE_PRIVILEGES) || false
  end

  alias_rule :destroy?, to: :create?

  params_filter do |params|
    params.permit(:award_id, :note, :expires_at)
  end
end
