# frozen_string_literal: true

class VehicleLoadoutPolicy < ApplicationPolicy
  alias_rule :index?, :create?, to: :access?
  alias_rule :show?, :slots?, :problems?, :activate?, :deactivate?, to: :use?

  def access?
    user.present?
  end

  def use?
    user.present? && (record.system? || manage?)
  end

  def manage?
    user.present? && user.id == record.user_id
  end

  default_rule :manage?

  relation_scope do |relation|
    relation.where(user_id: user.id)
  end
end
