require "test_helper"

class ServiceStateTest < ActiveSupport::TestCase
  test "fixture is valid" do
    assert service_states(:ssh_state).valid?
  end

  test "enforces one service row per server" do
    duplicate = service_states(:ssh_state).dup
    duplicate.checked_at = Time.current

    assert_not duplicate.valid?
    assert_includes duplicate.errors[:service_name], "has already been taken"
  end
end
