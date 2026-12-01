# frozen_string_literal: true

# Where the fleet's ships are stationed is read by every member, so anyone can
# see what an op in a system can field; arranging the Task Forces is for the
# officers who plan those ops.
class FleetTaskForcePolicy < FleetBasePolicy
  def index?
    accepted_fleet_membership.present?
  end

  alias_rule :show?, to: :index?

  def create?
    manage?
  end

  alias_rule :update?, :destroy?, :move?, to: :create?

  def manage?
    accepted_fleet_membership&.has_access?(FleetTaskForce::MANAGE_PRIVILEGES) || false
  end

  params_filter do |params|
    params.permit(:name, :short_description, :description, :home_location_id)
  end
end
