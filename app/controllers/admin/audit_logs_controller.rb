module Admin
  class AuditLogsController < BaseController
    def index
      authorize AuditLog

      @audit_logs = policy_scope(AuditLog).includes(:user, :auditable).order(occurred_at: :desc)
    end
  end
end
