# frozen_string_literal: true

# A member listed for a slot. A flight lists them by their squadron row, so
# leaving the squadron takes them off every list with it; a Task Force lists
# fleet members, who come off when they leave the fleet. The ship, when one is
# named, has to be the member's own.
module SlotCandidate
  extend ActiveSupport::Concern

  # What a rendered candidate reads: the member's name and the ship's model.
  RENDER_PRELOADS = [
    {fleet_squadron_membership: {fleet_membership: {user: User::AVATAR_PRELOADS}}},
    {fleet_member: {user: User::AVATAR_PRELOADS}},
    {vehicle: :model}
  ].freeze

  included do
    belongs_to :fleet_squadron_membership, optional: true
    belongs_to :fleet_member, class_name: "FleetMembership", foreign_key: :fleet_membership_id, optional: true
    belongs_to :vehicle, optional: true

    default_scope -> { order(position: :asc) }

    scope :for_fleet_membership, ->(fleet_membership_id) {
      where(fleet_membership_id:)
        .or(where(fleet_squadron_membership_id: FleetSquadronMembership.where(fleet_membership_id:).select(:id)))
    }

    validate :one_member
    validate :membership_belongs_to_the_fleet
    validate :fleet_member_belongs_to_the_fleet
    validate :vehicle_belongs_to_the_member
  end

  def fleet_membership
    fleet_squadron_membership ? fleet_squadron_membership.fleet_membership : fleet_member
  end

  private def one_member
    return if fleet_squadron_membership_id.present? ^ fleet_membership_id.present?

    errors.add(:base, :one_member)
  end

  private def membership_belongs_to_the_fleet
    return if fleet_squadron_membership.blank?

    squadron = fleet_squadron_membership.fleet_squadron
    squadron_id = slot_squadron_id
    return errors.add(:fleet_squadron_membership, :not_in_squadron) if squadron_id.present? && squadron.id != squadron_id

    fleet_id = slot_fleet_id
    return if fleet_id.blank? || squadron.fleet_id == fleet_id

    errors.add(:fleet_squadron_membership, :not_in_fleet)
  end

  # A flight's members are its squadron's, so a seat on one is never given to
  # the fleet at large.
  private def fleet_member_belongs_to_the_fleet
    return if fleet_member.blank?
    return errors.add(:fleet_member, :not_in_squadron) if slot_squadron_id.present?

    fleet_id = slot_fleet_id
    return if fleet_id.present? && fleet_member.fleet_id == fleet_id && fleet_member.kept? && fleet_member.accepted?

    errors.add(:fleet_member, :not_in_fleet)
  end

  private def vehicle_belongs_to_the_member
    return if vehicle.blank? || fleet_membership.blank?
    return if vehicle.user_id == fleet_membership.user_id

    errors.add(:vehicle, :not_owned)
  end
end
