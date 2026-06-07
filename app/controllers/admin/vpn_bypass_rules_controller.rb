module Admin
  class VpnBypassRulesController < BaseController
    before_action :set_vpn_bypass_rule, only: %i[edit update destroy]
    before_action :load_form_data, only: %i[new create edit update]

    def index
      authorize VpnBypassRule
      @vpn_bypass_rules = policy_scope(VpnBypassRule).includes(:vpn_servers).ordered
      @enabled_cidrs_count = VpnBypassRule.enabled_cidrs.size
      @assignments_count = VpnBypassRuleAssignment.count
    end

    def new
      authorize VpnBypassRule
      @vpn_bypass_rule = VpnBypassRule.new(enabled: true, position: next_position)
    end

    def create
      authorize VpnBypassRule
      @vpn_bypass_rule = VpnBypassRule.new(vpn_bypass_rule_params)

      if @vpn_bypass_rule.save
        redirect_to admin_vpn_bypass_rules_path, notice: "Правило белого списка создано."
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
      authorize @vpn_bypass_rule
    end

    def update
      authorize @vpn_bypass_rule

      if @vpn_bypass_rule.update(vpn_bypass_rule_params)
        redirect_to admin_vpn_bypass_rules_path, notice: "Правило белого списка обновлено."
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      authorize @vpn_bypass_rule
      @vpn_bypass_rule.destroy!

      redirect_to admin_vpn_bypass_rules_path, notice: "Правило белого списка удалено."
    end

    private

    def set_vpn_bypass_rule
      @vpn_bypass_rule = policy_scope(VpnBypassRule).find(params[:id])
    end

    def next_position
      VpnBypassRule.maximum(:position).to_i + 1
    end

    def load_form_data
      @vpn_servers = VpnServer.order(:name)
    end

    def vpn_bypass_rule_params
      params.require(:vpn_bypass_rule).permit(
        :name,
        :description,
        :domains_text,
        :cidrs_text,
        :enabled,
        :position,
        vpn_server_ids: []
      )
    end
  end
end
