require "net/http"
require "cgi"

# Sends a notification outside the app. Every channel switches on by itself when its
# keys are set in Render → Environment; until then the message is only written to the log.
#
#   Email (Resend):      RESEND_API_KEY, MAIL_FROM (e.g. "ThumpNation <rides@thumpnation.in>")
#   WhatsApp/SMS (Twilio): TWILIO_ACCOUNT_SID, TWILIO_AUTH_TOKEN,
#                        TWILIO_WHATSAPP_FROM (e.g. +14155238886), TWILIO_SMS_FROM
#   Links in messages:   APP_URL (default https://sportride.onrender.com)
#
# All providers are called over HTTPS, which Render's free plan allows (it blocks SMTP).
module NotificationChannels
  extend self

  def deliver(notification)
    user = notification.user
    sent = [ "in-app" ]
    sent << "email" if user.email_notifications && send_email(notification)
    if user.phone.present? && user.phone_channel.in?(%w[whatsapp sms])
      sent << user.phone_channel if send_text(notification, channel: user.phone_channel)
    end
    notification.update_column(:delivered_via, sent.join(", "))
  end

  def email_configured?
    ENV["RESEND_API_KEY"].present?
  end

  def text_configured?(channel)
    ENV["TWILIO_ACCOUNT_SID"].present? && ENV["TWILIO_AUTH_TOKEN"].present? &&
      ENV[channel == "whatsapp" ? "TWILIO_WHATSAPP_FROM" : "TWILIO_SMS_FROM"].present?
  end

  # Account emails (such as the sign-up confirmation) that are not in-app notifications.
  def send_raw_email(to:, subject:, text:, html:)
    unless email_configured?
      log "email not configured; would email #{to}: #{subject}"
      return false
    end

    post_json "https://api.resend.com/emails",
              { from: ENV.fetch("MAIL_FROM", "ThumpNation <onboarding@resend.dev>"),
                to: [ to ], subject: subject, text: text, html: html },
              "Authorization" => "Bearer #{ENV['RESEND_API_KEY']}"
  end

  private
    def link(notification)
      return if notification.url.blank?

      ENV.fetch("APP_URL", "https://sportride.onrender.com").chomp("/") + notification.url
    end

    def send_email(notification)
      unless email_configured?
        log "email not configured; would email #{notification.user.email_address}: #{notification.title}"
        return false
      end

      url = link(notification)
      text = [ notification.body, url ].compact.join("\n\n")
      html = "<p>#{CGI.escapeHTML(notification.body.to_s)}</p>"
      html += %(<p><a href="#{CGI.escapeHTML(url)}">#{CGI.escapeHTML(url)}</a></p>) if url

      send_raw_email(to: notification.user.email_address, subject: notification.title, text: text, html: html)
    end

    def send_text(notification, channel:)
      unless text_configured?(channel)
        log "#{channel} not configured; would message user #{notification.user_id}: #{notification.title}"
        return false
      end

      prefix = channel == "whatsapp" ? "whatsapp:" : ""
      from = ENV[channel == "whatsapp" ? "TWILIO_WHATSAPP_FROM" : "TWILIO_SMS_FROM"]
      body = [ notification.title, notification.body, link(notification) ].compact.join("\n")

      uri = URI("https://api.twilio.com/2010-04-01/Accounts/#{ENV['TWILIO_ACCOUNT_SID']}/Messages.json")
      request = Net::HTTP::Post.new(uri)
      request.basic_auth(ENV["TWILIO_ACCOUNT_SID"], ENV["TWILIO_AUTH_TOKEN"])
      request.set_form_data("From" => "#{prefix}#{from}", "To" => "#{prefix}#{notification.user.phone}", "Body" => body)
      perform(uri, request)
    end

    def post_json(url, payload, headers)
      uri = URI(url)
      request = Net::HTTP::Post.new(uri, headers.merge("Content-Type" => "application/json"))
      request.body = payload.to_json
      perform(uri, request)
    end

    def perform(uri, request)
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 10) do |http|
        http.request(request)
      end
      return true if response.is_a?(Net::HTTPSuccess)

      log "#{uri.host} answered #{response.code}: #{response.body.to_s.first(200)}"
      false
    rescue StandardError => e
      log "#{uri.host} failed: #{e.class}: #{e.message}"
      false
    end

    def log(message)
      Rails.logger.info("[notifications] #{message}")
    end
end
