require "test_helper"

class TelegramAccountTest < ActiveSupport::TestCase
  test "fixture is valid" do
    assert telegram_accounts(:admin_link).valid?
  end

  test "enforces unique telegram id" do
    duplicate = telegram_accounts(:admin_link).dup
    duplicate.user = users(:viewer)

    assert_not duplicate.valid?
    assert_includes duplicate.errors[:telegram_id], "has already been taken"
  end
end
