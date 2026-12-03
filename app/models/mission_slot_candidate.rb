# frozen_string_literal: true

# One member a template or flight slot is meant for, in order: the first is
# who the slot goes to, the rest step in when somebody before them cannot.
class MissionSlotCandidate < ApplicationRecord
  include SlotCandidate

  belongs_to :mission_slot, touch: true

  # Who flies a Task Force's ships is settled for each op, so its seats keep
  # no list of members.
  validate :slot_not_on_a_task_force

  private def slot_fleet_id
    mission_slot&.fleet_id
  end

  private def slot_not_on_a_task_force
    errors.add(:mission_slot, :task_force) if mission_slot&.task_force.present?
  end

  private def slot_squadron_id
    mission_slot&.flight&.fleet_squadron_id
  end
end
