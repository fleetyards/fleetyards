module Admin
  class ApiTokenPolicy < ApplicationPolicy
    # The record is the admin whose tokens are listed.
    def index?
      user.present? && (user.id == record.id || user.super_admin?)
    end

    def create?
      user.present?
    end

    def destroy?
      user.present? && (user.id == record.admin_user_id || user.super_admin?)
    end
  end
end
