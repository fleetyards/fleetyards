# frozen_string_literal: true

require "lexorank/rankable"

# A ladder of ranks in one of the fleet's divisions. A member holds one step on
# each track at a time, so a pilot can be a Lieutenant in the navy while still
# a Specialist in industry.
class FleetAwardTrack < ApplicationRecord
  has_paper_trail on: ::VersionedItem::RECORDED_EVENTS

  belongs_to :fleet, touch: true

  rank!(group_by: :fleet)

  has_many :fleet_awards, -> { order(rank: :asc) }, dependent: :destroy, inverse_of: :fleet_award_track

  # Checked here as well as on each step: the steps are destroyed one by one,
  # and a step that refuses would leave the track half deleted.
  before_destroy :check_restricted_handbook_pages, prepend: true

  validates :name,
    presence: true,
    length: {maximum: 255},
    uniqueness: {case_sensitive: false, scope: :fleet_id}

  before_create :set_rank

  private def check_restricted_handbook_pages
    award_ids = FleetAward.where(fleet_award_track_id: id).lock.pluck(:id)
    return unless FleetHandbookPage.where(min_fleet_award_id: award_ids).exists?

    errors.add(:base, :restricts_handbook_pages)
    throw(:abort)
  end

  private def set_rank
    return if rank.present?

    move_to_end
  end
end
