# frozen_string_literal: true

class VehicleLoadoutPolicy < ApplicationPolicy
  alias_rule :index?, :create?, to: :access?

  def access?
    user.present?
  end

  def manage?
    user.present? && user.id == record.user_id
  end

  default_rule :manage?

  relation_scope do |relation|
    relation.where(user_id: user.id)
  end
end
