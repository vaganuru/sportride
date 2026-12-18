class ApplicationController < ActionController::Base
  include Authentication
  include Captcha
  around_action :switch_locale
  helper_method :language_region

  private
    # Language: ?locale=xx link → saved in a cookie (and on the member's profile),
    # otherwise the member's saved choice, then the browser's language, then English.
    #
    # Region (India / Europe) decides which languages the menu offers. It comes from
    # ?region=… (the menu's region switch or the ride-list filter), else the chosen
    # language, else the saved cookie, else the browser (en-IN → India), else Europe.
    def switch_locale(&action)
      chosen = params[:locale].presence_in(User::LOCALES)
      locale = chosen || cookies[:locale].presence_in(User::LOCALES) ||
               Current.user&.locale.presence_in(User::LOCALES) || browser_locale || I18n.default_locale.to_s

      region = params[:region].presence_in(User::REGION_LOCALES.keys)
      region ||= User.region_for_locale(chosen) if chosen
      region ||= cookies[:region].presence_in(User::REGION_LOCALES.keys)
      region ||= User.region_for_locale(locale) || browser_region || "europe"

      # A language from the other region (e.g. Hindi after switching to Europe) falls back to English.
      # Otherwise (e.g. a saved Hindi profile) the region follows the language.
      unless User::REGION_LOCALES[region].include?(locale.to_s)
        if params[:region].present?
          locale = "en"
        else
          region = User.region_for_locale(locale)
        end
      end

      remember_language(chosen || (locale if params[:region].present?), region)
      @language_region = region
      I18n.with_locale(locale, &action)
    end

    def remember_language(locale, region)
      cookies.permanent[:region] = { value: region, same_site: :lax } if cookies[:region] != region
      return unless locale

      cookies.permanent[:locale] = { value: locale, same_site: :lax }
      Current.user.update_column(:locale, locale) if Current.user && Current.user.locale != locale
    end

    def language_region
      @language_region || "europe"
    end

    def accepted_languages
      request.headers["Accept-Language"].to_s.scan(/([a-z]{2})(?:-([A-Za-z]{2}))?/)
    end

    def browser_locale
      accepted_languages.map(&:first).find { |code| code.in?(User::LOCALES) }
    end

    def browser_region
      "india" if accepted_languages.any? { |_, country| country.to_s.upcase == "IN" }
    end
end
