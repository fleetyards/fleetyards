# frozen_string_literal: true

# Anybody signed in may create or join a squad; membership itself is checked
# against the squad, which has no record to authorize against.
class SquadPolicy < ApplicationPolicy
  alias_rule :show?, :join?, :leave?, to: :create?

  def create?
    user.present?
  end
end
