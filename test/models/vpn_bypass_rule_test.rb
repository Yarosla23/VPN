require "test_helper"

class VpnBypassRuleTest < ActiveSupport::TestCase
  test "fixture is valid" do
    assert vpn_bypass_rules(:ozon).valid?
  end

  test "normalizes domain and cidr text" do
    rule = VpnBypassRule.new(
      name: "Yandex",
      domains_text: "Yandex.ru\n*.Yandex.ru\n\n yastatic.net ",
      cidrs_text: " 203.0.113.0/24\n203.0.113.0/24\n",
      position: 1
    )

    assert rule.valid?
    assert_equal [ "yandex.ru", "*.yandex.ru", "yastatic.net" ], rule.domains
    assert_equal [ "203.0.113.0/24" ], rule.cidrs
  end

  test "rejects invalid cidr" do
    rule = VpnBypassRule.new(name: "Broken", cidrs_text: "not-a-cidr")

    assert_not rule.valid?
    assert rule.errors[:cidrs].any?
  end

  test "returns cidrs only from enabled rules" do
    assert_equal [ "203.0.113.0/24" ], VpnBypassRule.enabled_cidrs
  end
end
