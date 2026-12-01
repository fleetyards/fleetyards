# frozen_string_literal: true

# Only a ship's owner puts it into a Task Force: they sanction their own ship,
# or accept an officer's request for it. Officers may ask for a member's ship
# and take one out again; the owner may always withdraw theirs.
class FleetTaskForceVehiclePolicy < FleetBasePolicy
  def create?
    return false if accepted_fleet_membership.blank?
    return owner? if record.accepted?

    !owner? && manage?
  end

  def accept?
    record.requested? && owner?
  end

  def destroy?
    owner? || manage?
  end

  private def owner?
    accepted_fleet_membership.present? && record.vehicle&.user_id == user&.id
  end

  private def manage?
    accepted_fleet_membership&.has_access?(FleetTaskForce::MANAGE_PRIVILEGES) || false
  end
end
