module Admin
  class BaseController < ApplicationController
    layout "admin"

    before_action :authenticate_user!
    after_action :verify_authorized

    private

    def user_not_authorized
      redirect_to root_path, alert: t("controllers.admin_unauthorized")
    end
  end
end
