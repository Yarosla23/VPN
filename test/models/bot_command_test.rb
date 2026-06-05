require "test_helper"

class BotCommandTest < ActiveSupport::TestCase
  test "fixture is valid" do
    assert bot_commands(:status_request).valid?
  end

  test "requires received_at" do
    command = bot_commands(:status_request).dup
    command.received_at = nil

    assert_not command.valid?
    assert_includes command.errors[:received_at], "can't be blank"
  end
end
