module Admin
  class DashboardController < BaseController
    def show
      authorize :dashboard, :show?

      @vpn_servers = policy_scope(VpnServer).order(:name)
      @primary_server = @vpn_servers.first
      @vpn_configs_count = policy_scope(VpnConfig).count
      @vpn_configs = policy_scope(VpnConfig).includes(:user, :vpn_server).order(created_at: :desc).limit(5)
      @config_status_counts = policy_scope(VpnConfig).group(:status).count
      @audit_logs_count = policy_scope(AuditLog).count
      @recent_audit_logs = policy_scope(AuditLog).includes(:user, :auditable).order(occurred_at: :desc).limit(6)
      @service_states = ServiceState.joins(:vpn_server).merge(policy_scope(VpnServer)).includes(:vpn_server).order(:service_name).limit(12)
      @primary_service_states = @primary_server ? @primary_server.service_states.order(:service_name).index_by(&:service_name) : {}
      @latest_metrics = ServerMetric
        .joins(:vpn_server)
        .merge(policy_scope(VpnServer))
        .includes(:vpn_server)
        .order(collected_at: :desc)
        .limit(3)
      @metric_history = @primary_server ? @primary_server.server_metrics.order(:collected_at).last(12) : []
      @latest_primary_metric = @metric_history.last
    end
  end
end
