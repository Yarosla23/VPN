class VpnBypassRuleAssignment < ApplicationRecord
  belongs_to :vpn_server
  belongs_to :vpn_bypass_rule

  validates :vpn_bypass_rule_id, uniqueness: { scope: :vpn_server_id }
end
