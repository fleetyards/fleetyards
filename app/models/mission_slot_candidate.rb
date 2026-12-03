# frozen_string_literal: true

# One member a template or flight slot is meant for, in order: the first is
# who the slot goes to, the rest step in when somebody before them cannot.
class MissionSlotCandidate < ApplicationRecord
  include SlotCandidate

  belongs_to :mission_slot, touch: true

  # A Task Force has no squadron: its seats list fleet members.
  validate :task_force_lists_fleet_members

  private def slot_fleet_id
    mission_slot&.fleet_id
  end

  private def task_force_lists_fleet_members
    return if fleet_squadron_membership_id.blank? || mission_slot&.task_force.blank?

    errors.add(:fleet_squadron_membership, :task_force)
  end

  private def slot_squadron_id
    mission_slot&.flight&.fleet_squadron_id
  end
end
