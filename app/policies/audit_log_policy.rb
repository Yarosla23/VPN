class AuditLogPolicy < ApplicationPolicy
  def index?
    active_user?
  end

  class Scope < Scope
    def resolve
      return scope.none unless user&.active?

      scope.order(occurred_at: :desc)
    end
  end
end
