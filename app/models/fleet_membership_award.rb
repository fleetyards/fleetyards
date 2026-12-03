# frozen_string_literal: true

# An award a member holds. A qualification is held once and renewed in place,
# a commendation can be given again for each new deed, and a rank replaces the
# member's step on the same track.
class FleetMembershipAward < ApplicationRecord
  NOTE_LIMIT = 1000

  belongs_to :fleet_membership
  belongs_to :fleet_award
  belongs_to :fleet_award_track, optional: true
  belongs_to :awarded_by, class_name: "User", optional: true

  validates :note, length: {maximum: NOTE_LIMIT}, allow_blank: true
  validates :awarded_at, presence: true

  validate :award_belongs_to_the_fleet
  validate :only_qualifications_expire
  validate :member_is_accepted

  before_validation :copy_track_from_award
  before_validation -> { self.awarded_at ||= Time.current }

  # Expired qualifications stay on record but no longer count.
  scope :current, -> { where(expires_at: nil).or(where(arel_table[:expires_at].gt(Time.current))) }

  def expired?
    expires_at.present? && expires_at <= Time.current
  end

  # Under the member's row lock, so two officers acting at once cannot leave a
  # member with two steps on one track or two copies of a qualification.
  def self.grant!(membership:, award:, awarded_by:, note: nil, expires_at: nil)
    transaction do
      membership.lock!

      record =
        if award.qualification?
          membership.fleet_membership_awards.find_or_initialize_by(fleet_award: award)
        else
          membership.fleet_membership_awards.new(fleet_award: award)
        end

      if award.rank? && award.fleet_award_track_id.present?
        membership.fleet_membership_awards
          .where(fleet_award_track_id: award.fleet_award_track_id)
          .where.not(id: record.id)
          .delete_all
      end

      record.assign_attributes(awarded_by:, note:, expires_at:, awarded_at: Time.current)
      record.save!
      record
    end
  end

  private def copy_track_from_award
    self.fleet_award_track_id = fleet_award&.fleet_award_track_id
  end

  private def award_belongs_to_the_fleet
    return if fleet_award.blank? || fleet_membership.blank?
    return if fleet_award.fleet_id == fleet_membership.fleet_id

    errors.add(:fleet_award, :not_this_fleets)
  end

  private def only_qualifications_expire
    return if expires_at.blank? || fleet_award.blank? || fleet_award.qualification?

    errors.add(:expires_at, :only_for_qualifications)
  end

  private def member_is_accepted
    return if fleet_membership.blank? || fleet_membership.accepted?

    errors.add(:fleet_membership, :not_accepted)
  end
end
