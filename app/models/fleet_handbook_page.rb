# frozen_string_literal: true

require "lexorank/rankable"

# Reference material a fleet writes for its members: procedures, training,
# the answers to a promotion test. A page can be held back for members at or
# above a fleet role or a step on an award track, so the people who teach a
# rank can read what those being taught must not.
class FleetHandbookPage < ApplicationRecord
  has_paper_trail on: ::VersionedItem::RECORDED_EVENTS

  AVAILABLE_PRIVILEGES = [
    "fleet:handbook:manage"
  ].freeze

  DEFAULT_PRIVILEGES = {
    admin: [],
    officer: ["fleet:handbook:manage"],
    member: []
  }.freeze

  MANAGE_PRIVILEGES = ["fleet:manage", "fleet:handbook:manage"].freeze

  TITLE_LIMIT = 255
  BODY_LIMIT = 50_000

  belongs_to :fleet, touch: true
  belongs_to :author, class_name: "User", optional: true
  belongs_to :min_fleet_role, class_name: "FleetRole", optional: true, inverse_of: :restricted_handbook_pages
  belongs_to :min_fleet_award, class_name: "FleetAward", optional: true, inverse_of: :restricted_handbook_pages

  rank!(group_by: :fleet)

  validates :title, presence: true, length: {maximum: TITLE_LIMIT}
  validates :body, length: {maximum: BODY_LIMIT}, allow_blank: true
  validate :one_restriction
  validate :role_belongs_to_the_fleet
  validate :award_is_a_step_of_this_fleet

  before_create :set_rank

  # The membership's place in the fleet, read once for a whole list of pages.
  Reader = Struct.new(:membership, :manager, :role_order, :held_steps) do
    def self.for(membership)
      return new(nil, false, [], {}) if membership.blank?

      new(
        membership,
        membership.has_access?(MANAGE_PRIVILEGES),
        membership.fleet.fleet_roles.ranked.pluck(:id),
        membership.fleet_membership_awards
          .where.not(fleet_award_track_id: nil)
          .joins(:fleet_award)
          .pluck(:fleet_award_track_id, "fleet_awards.rank")
          .to_h
      )
    end
  end

  def self.readable_by(membership, pages)
    reader = Reader.for(membership)
    pages.select { |page| page.readable_by?(reader) }
  end

  def restricted?
    min_fleet_role_id.present? || min_fleet_award_id.present?
  end

  def readable_by?(reader)
    reader = Reader.for(reader) unless reader.is_a?(Reader)
    return false if reader.membership.blank?
    return true if reader.manager || !restricted?

    if min_fleet_role_id.present?
      held = reader.role_order.index(reader.membership.fleet_role_id)
      required = reader.role_order.index(min_fleet_role_id)
      return held.present? && required.present? && held <= required
    end

    held_rank = reader.held_steps[min_fleet_award.fleet_award_track_id]
    held_rank.present? && held_rank >= min_fleet_award.rank
  end

  private def one_restriction
    return unless min_fleet_role_id.present? && min_fleet_award_id.present?

    errors.add(:base, :one_restriction)
  end

  # Read under a share lock: a role or step being deleted right now either
  # waits for this page to commit and then sees it, or is already gone here.
  private def role_belongs_to_the_fleet
    return if min_fleet_role_id.blank?

    role = FleetRole.lock("FOR SHARE").find_by(id: min_fleet_role_id)

    errors.add(:min_fleet_role, :not_this_fleets) if role.blank? || role.fleet_id != fleet_id
  end

  private def award_is_a_step_of_this_fleet
    return if min_fleet_award_id.blank?

    award = FleetAward.lock("FOR SHARE").find_by(id: min_fleet_award_id)

    if award.blank? || award.fleet_id != fleet_id
      errors.add(:min_fleet_award, :not_this_fleets)
    elsif !award.rank?
      errors.add(:min_fleet_award, :not_a_rank)
    end
  end

  private def set_rank
    return if rank.present?

    move_to_end
  end
end
