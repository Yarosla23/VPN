require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "defaults to active viewer" do
    user = User.new(email: "new@example.com", password: "Password123!")

    assert user.viewer?
    assert user.active?
  end

  test "inactive users cannot authenticate" do
    user = users(:viewer)
    user.active = false

    assert_not user.active_for_authentication?
    assert_equal :inactive, user.inactive_message
  end
end
