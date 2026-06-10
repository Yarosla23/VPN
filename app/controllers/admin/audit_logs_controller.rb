module Admin
  class AuditLogsController < BaseController
    def index
      @audit_logs = AuditLog.includes(:user, :auditable).order(occurred_at: :desc)
    end
  end
end
