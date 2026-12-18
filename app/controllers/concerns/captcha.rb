require "net/http"

# Cloudflare Turnstile CAPTCHA (free). Switched on by two Render environment variables:
#   TURNSTILE_SITE_KEY   (public, shown in the page)
#   TURNSTILE_SECRET_KEY (private, used to check the answer)
# Without them (development, tests, or before you add them) the check is skipped.
module Captcha
  extend ActiveSupport::Concern
  VERIFY_URL = URI("https://challenges.cloudflare.com/turnstile/v0/siteverify")

  included do
    helper_method :captcha_site_key
  end

  def self.enabled?
    ENV["TURNSTILE_SITE_KEY"].present? && ENV["TURNSTILE_SECRET_KEY"].present?
  end

  private
    def captcha_site_key
      ENV["TURNSTILE_SITE_KEY"] if Captcha.enabled?
    end

    def captcha_passed?
      return true unless Captcha.enabled?

      token = params["cf-turnstile-response"].to_s
      return false if token.blank? || token.length > 2048

      response = Net::HTTP.start(VERIFY_URL.host, VERIFY_URL.port, use_ssl: true, open_timeout: 5, read_timeout: 5) do |http|
        request = Net::HTTP::Post.new(VERIFY_URL)
        request.set_form_data("secret" => ENV["TURNSTILE_SECRET_KEY"], "response" => token, "remoteip" => request_ip)
        http.request(request)
      end
      JSON.parse(response.body)["success"] == true
    rescue StandardError => e
      Rails.logger.warn("[captcha] check failed: #{e.class}: #{e.message}")
      false
    end

    def request_ip
      request.remote_ip
    end
end
