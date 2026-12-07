# frozen_string_literal: true

# Every member reads the pages open to them; a page restricted to a higher rank
# is not there at all for those below it.
class FleetHandbookPagePolicy < FleetBasePolicy
  def index?
    accepted_fleet_membership.present?
  end

  def show?
    record.readable_by?(accepted_fleet_membership)
  end

  def create?
    manage?
  end

  alias_rule :update?, :destroy?, :move?, to: :create?

  def manage?
    accepted_fleet_membership&.has_access?(FleetHandbookPage::MANAGE_PRIVILEGES) || false
  end

  params_filter do |params|
    params.permit(:title, :body, :min_fleet_role_id, :min_fleet_award_id)
  end
end
