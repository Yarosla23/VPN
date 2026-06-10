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

  test "builds xray client json" do
    config = vpn_configs(:xray_config)
    payload = JSON.parse(config.config_file_content)

    assert_equal "json", config.config_filename.split(".").last
    assert_equal "proxy", payload.fetch("outbounds").first.fetch("tag")
    assert_includes payload.dig("routing", "rules").first.fetch("domain"), "domain:ozon.ru"
  end
end
