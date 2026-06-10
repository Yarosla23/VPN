module Admin
  class DashboardController < BaseController
    DashboardData = Data.define(:vpn_servers, :config_status_counts, :audit_logs_count, :vpn_configs, :recent_audit_logs)

    def show
      render :show, locals: { dashboard: dashboard_data }
    end

    private

    def dashboard_data
      DashboardData.new(
        vpn_servers: VpnServer.includes(:service_states).order(:name),
        config_status_counts: VpnConfig.group(:status).count,
        audit_logs_count: AuditLog.count,
        vpn_configs: recent_vpn_configs,
        recent_audit_logs:
      )
    end

    def recent_vpn_configs
      VpnConfig.includes(:user, :vpn_server).order(created_at: :desc).limit(5)
    end

    def recent_audit_logs
      AuditLog.includes(:user, :auditable).order(occurred_at: :desc).limit(6)
    end
  end
end
