require "test_helper"

class VpnConfigTest < ActiveSupport::TestCase
  test "fixture is valid" do
    assert vpn_configs(:draft_config).valid?
  end

  test "belongs to optional user" do
    config = vpn_configs(:draft_config).dup
    config.uuid = SecureRandom.uuid
    config.user = nil

    assert config.valid?
  end

  test "builds allowed ips from config server bypass rules" do
    allowed_ips = vpn_configs(:active_config).client_allowed_ips

    assert_not_includes allowed_ips, "203.0.113.0/24"
    assert_includes allowed_ips, "::/0"
  end
end
