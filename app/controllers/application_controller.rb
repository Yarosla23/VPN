class ApplicationController < ActionController::Base
  include Pundit::Authorization

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  rescue_from Pundit::NotAuthorizedError, with: :user_not_authorized

  private

  def after_sign_in_path_for(_resource)
    admin_root_path
  end

  def after_sign_out_path_for(_scope)
    root_path
  end

  def user_not_authorized
    redirect_to root_path, alert: t("controllers.unauthorized")
  end
end
