require "test_helper"

module Admin
  class DashboardControllerTest < ActionDispatch::IntegrationTest
    test "redirects anonymous users to sign in" do
      get admin_root_path

      assert_redirected_to new_user_session_path
    end

    test "allows active users to view dashboard" do
      sign_in users(:admin)

      get admin_root_path

      assert_response :success
      assert_select "h1", "Admin console"
      assert_select "p", text: users(:admin).email
    end
  end
end
