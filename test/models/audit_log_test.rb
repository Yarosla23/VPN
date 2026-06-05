require "test_helper"

class AuditLogTest < ActiveSupport::TestCase
  test "fixture is valid" do
    assert audit_logs(:config_created).valid?
  end

  test "supports polymorphic auditable" do
    log = audit_logs(:config_created)

    assert_equal vpn_configs(:draft_config), log.auditable
  end
end
