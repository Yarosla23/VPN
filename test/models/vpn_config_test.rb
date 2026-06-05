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
end
