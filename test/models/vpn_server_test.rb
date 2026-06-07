require "test_helper"

class VpnServerTest < ActiveSupport::TestCase
  test "fixture is valid" do
    assert vpn_servers(:primary).valid?
  end

  test "requires unique host" do
    duplicate = vpn_servers(:primary).dup
    duplicate.name = "Duplicate"

    assert_not duplicate.valid?
    assert_includes duplicate.errors[:host], "has already been taken"
  end

  test "returns cidrs from assigned enabled bypass rules" do
    assert_equal [ "203.0.113.0/24" ], vpn_servers(:primary).vpn_bypass_cidrs
  end
end
