# frozen_string_literal: true

# An award a member needs to sign up for a slot. A rank asks for that step or
# any higher one on its track.
class FleetEventSlotRequiredAward < ApplicationRecord
  belongs_to :fleet_event_slot, touch: true
  belongs_to :fleet_award

  validates :fleet_award_id, uniqueness: {scope: :fleet_event_slot_id}

  # Whether these awards, held now, meet the requirement.
  def met_by?(held_awards)
    return held_awards.any? { |held| held.id == fleet_award_id } unless fleet_award.rank?

    held_awards.any? do |held|
      held.fleet_award_track_id == fleet_award.fleet_award_track_id && held.rank >= fleet_award.rank
    end
  end
end
