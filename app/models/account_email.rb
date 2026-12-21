require "cgi"

# The sign-up confirmation email, in the language the member is using.
module AccountEmail
  extend self

  def send_verification(user)
    token = user.generate_token_for(:email_verification)
    url = ENV.fetch("APP_URL", "https://sportride.onrender.com").chomp("/") +
          Rails.application.routes.url_helpers.email_verification_path(token)

    hello = I18n.t("verify.email_hello", name: user.first_name)
    body = I18n.t("verify.email_body")
    ignore = I18n.t("verify.email_ignore")
    button = I18n.t("verify.email_button")
    e = ->(text) { CGI.escapeHTML(text.to_s) }

    html = <<~HTML
      <div style="font-family:Arial,sans-serif;font-size:16px;line-height:1.5;color:#17202B">
        <p>#{e.(hello)}</p>
        <p>#{e.(body)}</p>
        <p><a href="#{e.(url)}" style="display:inline-block;background:#F29A1F;color:#17202B;font-weight:bold;padding:12px 20px;border-radius:10px;text-decoration:none">#{e.(button)}</a></p>
        <p style="font-size:13px;color:#555">#{e.(url)}</p>
        <p style="font-size:13px;color:#555">#{e.(ignore)}</p>
        <p>ThumpNation</p>
      </div>
    HTML

    NotificationChannels.send_raw_email(
      to: user.email_address,
      subject: I18n.t("verify.email_subject"),
      text: [ hello, body, url, ignore, "ThumpNation" ].join("\n\n"),
      html: html
    )
  end
end
