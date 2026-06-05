class VpnConfigPolicy < ApplicationPolicy
  def index?
    active_user?
  end

  def show?
    active_user?
  end

  def create?
    operator_or_admin?
  end

  def update?
    operator_or_admin?
  end

  def destroy?
    admin?
  end

  def download_config?
    active_user?
  end

  class Scope < Scope
    def resolve
      return scope.none unless user&.active?

      scope.all
    end
  end
end
