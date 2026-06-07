module Admin
  class VpnServersController < BaseController
    before_action :set_vpn_server, only: %i[show edit update sync_configs refresh_monitoring deploy_script ping status]
    before_action :load_form_data, only: %i[new create edit update]

    def index
      authorize VpnServer
      @vpn_servers = policy_scope(VpnServer).includes(:service_states, :server_metrics).order(:name)
    end

    def show
      authorize @vpn_server
      @vpn_configs = policy_scope(@vpn_server.vpn_configs).includes(:user).order(created_at: :desc)
      @service_states = @vpn_server.service_states.order(:service_name)
      @latest_metrics = @vpn_server.server_metrics.order(collected_at: :desc).limit(10)
    end

    def new
      authorize VpnServer
      @vpn_server = VpnServer.new(
        vpn_type: :amneziawg,
        status: :active,
        ssh_port: 22,
        ssh_user: "root",
        ssh_verify_host_key: "never",
        command_wrapper: "/usr/local/sbin/andvpn-admin",
        vpn_bypass_rule_ids: @vpn_bypass_rules.enabled.ids
      )
    end

    def create
      authorize VpnServer
      @vpn_server = VpnServer.new(vpn_server_params)

      if @vpn_server.save
        redirect_to admin_vpn_server_path(@vpn_server), notice: t("controllers.vpn_server_created")
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
      authorize @vpn_server
    end

    def update
      authorize @vpn_server

      attrs = vpn_server_params
      attrs.delete(:ssh_password) if attrs[:ssh_password].blank?
      attrs.delete(:ssh_private_key) if attrs[:ssh_private_key].blank?

      if @vpn_server.update(attrs)
        redirect_to admin_vpn_server_path(@vpn_server), notice: t("controllers.vpn_server_updated")
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def sync_configs
      authorize @vpn_server, :sync_configs?

      result = Vpn::ConfigSyncer.call(
        vpn_server: @vpn_server,
        actor: current_user,
        ip_address: request.remote_ip
      )

      redirect_to admin_vpn_server_path(@vpn_server),
                  result.success? ? { notice: result.message } : { alert: result.message }
    end

    def refresh_monitoring
      authorize @vpn_server, :refresh_monitoring?

      result = Server::ObservabilityRefresher.call(
        vpn_server: @vpn_server,
        actor: current_user,
        ip_address: request.remote_ip
      )

      redirect_to admin_vpn_server_path(@vpn_server),
                  result.success? ? { notice: result.message } : { alert: result.message }
    end

    def deploy_script
      authorize @vpn_server, :deploy_script?

      result = Server::ScriptDeployer.call(vpn_server: @vpn_server)

      redirect_to admin_vpn_server_path(@vpn_server),
                  result.success? ? { notice: result.message } : { alert: result.message }
    end

    # Enqueues a background SSH health check; returns current status immediately.
    def ping
      authorize @vpn_server, :ping?

      PingServerJob.perform_later(@vpn_server.id)

      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.update(
            "server-status-#{@vpn_server.id}",
            partial: "admin/vpn_servers/status_frame",
            locals: { vpn_server: @vpn_server, checking: true }
          )
        end
        format.html { redirect_to admin_vpn_server_path(@vpn_server) }
      end
    end

    # Reads current status from DB (fast, no SSH). Used for polling.
    def status
      authorize @vpn_server, :ping?
      @vpn_server.reload

      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.update(
            "server-status-#{@vpn_server.id}",
            partial: "admin/vpn_servers/status_frame",
            locals: { vpn_server: @vpn_server, checking: false }
          )
        end
        format.html { redirect_to admin_vpn_server_path(@vpn_server) }
      end
    end

    private

    def set_vpn_server
      @vpn_server = policy_scope(VpnServer).find(params[:id])
    end

    def load_form_data
      @vpn_bypass_rules = VpnBypassRule.ordered
    end

    def vpn_server_params
      params.require(:vpn_server).permit(
        :name, :host, :ssh_port, :ssh_user, :vpn_type, :status,
        :ssh_password, :ssh_private_key, :ssh_verify_host_key, :command_wrapper,
        vpn_bypass_rule_ids: []
      )
    end
  end
end
