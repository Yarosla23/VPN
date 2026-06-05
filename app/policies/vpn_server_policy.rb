class VpnServerPolicy < ApplicationPolicy
  def index?
    active_user?
  end

  def show?
    active_user?
  end

  def create?
    admin?
  end

  def update?
    admin?
  end

  def sync_configs?
    operator_or_admin?
  end

  def refresh_monitoring?
    operator_or_admin?
  end

  def deploy_script?
    admin?
  end

  def ping?
    operator_or_admin?
  end

  def status?
    active_user?
  end

  class Scope < Scope
    def resolve
      return scope.none unless user&.active?

      scope.all
    end
  end
end
