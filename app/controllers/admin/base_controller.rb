module Admin
  class BaseController < ApplicationController
    before_action :require_organizer

    private
      # Signed-out visitors get the admin sign-in form right at the URL they asked for
      # (e.g. https://sportride.onrender.com/admin) instead of the member sign-in page.
      def request_authentication
        session[:return_to_after_authenticating] = request.url if request.method_symbol.in?(%i[get head])
        if request.method_symbol.in?(%i[get head])
          render "admin/sessions/new", status: :ok
        else
          redirect_to admin_root_path, alert: "Please sign in as an admin."
        end
      end

      def require_organizer
        return if Current.user&.organizer?

        flash.now[:alert] = "That account doesn't have admin access. Sign in with an admin account."
        render "admin/sessions/new", status: :forbidden
      end
  end
end
