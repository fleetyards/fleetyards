# frozen_string_literal: true

# Every member sees the fleet's awards, since they are shown on the roster;
# defining them is for the officers who hand them out.
class FleetAwardPolicy < FleetBasePolicy
  def index?
    accepted_fleet_membership.present?
  end

  alias_rule :show?, to: :index?

  def create?
    manage?
  end

  alias_rule :update?, :destroy?, :move?, :catalogue?, :adopt?, to: :create?

  def manage?
    accepted_fleet_membership&.has_access?(FleetAward::MANAGE_PRIVILEGES) || false
  end

  params_filter(:create) do |params|
    params.permit(:kind, :track_id, :name, :description, :color, :symbol, :icon)
  end

  params_filter do |params|
    params.permit(:name, :description, :color, :symbol, :icon)
  end
end
