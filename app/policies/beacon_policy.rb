# frozen_string_literal: true

class BeaconPolicy < ApplicationPolicy
  # Which beacon somebody may close or answer is a matter of finding it: the
  # controller looks only among their own, and the scope below.
  alias_rule :create?, :close?, :respond?, :withdraw?, :decline?, to: :index?

  def index?
    user.present?
  end

  relation_scope do |relation|
    relation.merge(Beacon.for(user))
  end
end
