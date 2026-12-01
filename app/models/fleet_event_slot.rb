# frozen_string_literal: true

class FleetEventSlot < ApplicationRecord
  include SlotRole

  belongs_to :slottable, polymorphic: true, touch: true
  belongs_to :model_position, optional: true
  belongs_to :source_slot, class_name: "MissionSlot", optional: true
  has_many :fleet_event_signups, dependent: :destroy
  has_many :fleet_event_slot_candidates, dependent: :destroy
  has_many :fleet_event_slot_required_awards, dependent: :delete_all
  has_many :required_awards, through: :fleet_event_slot_required_awards, source: :fleet_award

  attr_readonly :lead

  validates :title, presence: true
  validates :slottable_type, inclusion: {in: %w[FleetEventTeam FleetEventShip]}
  validates :signup_approval,
    inclusion: {in: FleetEvent::SIGNUP_APPROVALS},
    allow_nil: true

  validate :required_awards_belong_to_the_fleet

  # The awards it asks for that this membership does not hold now. Expired
  # qualifications do not count.
  def missing_awards_for(membership)
    return [] if fleet_event_slot_required_awards.empty?

    held = FleetAward.where(id: membership.fleet_membership_awards.current.select(:fleet_award_id)).to_a

    fleet_event_slot_required_awards.includes(:fleet_award).reject { |requirement| requirement.met_by?(held) }.map(&:fleet_award)
  end

  def fleet_event
    case slottable
    when FleetEventTeam
      slottable.fleet_event
    when FleetEventShip
      slottable.fleet_event_team.fleet_event
    end
  end

  # The lead seat's name is the app's, in the reader's language; the stored
  # title is only the fallback for a reader with none.
  def display_title
    lead? ? I18n.t("labels.slots.lead", default: title) : title
  end

  def derived?
    model_position_id.present?
  end

  def position_type
    model_position&.position_type
  end

  def active_signups
    fleet_event_signups.where.not(status: "withdrawn")
  end

  private def required_awards_belong_to_the_fleet
    fleet_id = fleet_event&.fleet_id
    return if fleet_id.blank?

    stray = required_awards.reject { |award| award.fleet_id == fleet_id }
    return if stray.empty?

    errors.add(:required_awards, :not_this_fleets, names: stray.map(&:name).to_sentence)
  end
end
