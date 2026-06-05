module Admin
  class VpnConfigsController < BaseController
    before_action :set_vpn_config, only: %i[show edit update destroy download_config qr_code]
    before_action :load_form_data, only: %i[new create edit update]

    def index
      authorize VpnConfig
      @vpn_configs = policy_scope(VpnConfig).includes(:user, :vpn_server).order(created_at: :desc)
    end

    def show
      authorize @vpn_config
    end

    def new
      authorize VpnConfig
      @vpn_config = VpnConfig.new(status: :draft, vpn_server: @vpn_servers.first)
    end

    def create
      authorize VpnConfig
      vpn_server = policy_scope(VpnServer).find(vpn_config_create_params.fetch(:vpn_server_id))
      user = vpn_config_create_params[:user_id].present? ? User.find(vpn_config_create_params[:user_id]) : nil
      result = Vpn::ConfigCreator.call(
        vpn_server:,
        attributes: {
          name: vpn_config_create_params.fetch(:name),
          user:,
          assigned_to_label: vpn_config_create_params[:assigned_to_label]
        },
        actor: current_user,
        ip_address: request.remote_ip
      )
      @vpn_config = result.vpn_config

      if result.success?
        redirect_to admin_vpn_config_path(@vpn_config), notice: result.message
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
      authorize @vpn_config
    end

    def update
      authorize @vpn_config

      if @vpn_config.update(vpn_config_update_params)
        redirect_to admin_vpn_config_path(@vpn_config), notice: t("controllers.vpn_config_updated")
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      authorize @vpn_config
      @vpn_config.destroy!
      redirect_to admin_vpn_configs_path, notice: t("controllers.vpn_config_deleted")
    end

    def download_config
      authorize @vpn_config, :download_config?
      content = @vpn_config.config_file_content
      return redirect_to admin_vpn_config_path(@vpn_config), alert: t("controllers.no_config_available") unless content

      send_data content,
                filename: @vpn_config.config_filename,
                type: "text/plain",
                disposition: "attachment"
    end

    def qr_code
      authorize @vpn_config, :download_config?
      svg = @vpn_config.qr_svg
      return head :not_found unless svg

      render html: svg.html_safe, layout: false, content_type: "image/svg+xml"
    end

    private

    def set_vpn_config
      @vpn_config = policy_scope(VpnConfig).find(params[:id])
    end

    def load_form_data
      @vpn_servers = policy_scope(VpnServer).order(:name)
      @users = User.where(active: true).order(:email)
    end

    def vpn_config_create_params
      params.require(:vpn_config).permit(
        :vpn_server_id,
        :user_id,
        :name,
        :assigned_to_label
      )
    end

    def vpn_config_update_params
      params.require(:vpn_config).permit(:user_id, :name)
    end
  end
end
