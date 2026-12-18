class ApplicationController < ActionController::Base
  include Authentication
  around_action :switch_locale

  private
    # Language: ?locale=hi link → saved in a cookie (and on the member's profile),
    # otherwise the member's saved choice, then the browser's language, then English.
    def switch_locale(&action)
      chosen = params[:locale].presence_in(User::LOCALES)
      if chosen
        cookies.permanent[:locale] = { value: chosen, same_site: :lax }
        Current.user.update_column(:locale, chosen) if Current.user && Current.user.locale != chosen
      end
      locale = chosen || cookies[:locale].presence_in(User::LOCALES) ||
               Current.user&.locale.presence_in(User::LOCALES) || browser_locale || I18n.default_locale
      I18n.with_locale(locale, &action)
    end

    def browser_locale
      request.headers["Accept-Language"].to_s.scan(/([a-z]{2})(?:-[A-Za-z]{2})?/).flatten
             .find { |code| code.in?(User::LOCALES) }
    end
end
