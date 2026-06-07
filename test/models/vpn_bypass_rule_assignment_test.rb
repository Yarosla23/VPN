require "test_helper"

class VpnBypassRuleAssignmentTest < ActiveSupport::TestCase
  test "fixture is valid" do
    assert vpn_bypass_rule_assignments(:primary_ozon).valid?
  end

  test "enforces one assignment per server and rule" do
    duplicate = vpn_bypass_rule_assignments(:primary_ozon).dup

    assert_not duplicate.valid?
    assert duplicate.errors[:vpn_bypass_rule_id].any?
  end
end
