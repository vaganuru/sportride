# One rule for every phone number in the app (riders, crews, partners, emergency contacts).
#   India: +91 and exactly 10 digits starting with 6, 7, 8 or 9 (mobile numbers).
#   Elsewhere: + country code and number, 7 to 15 digits in all.
# Riders may type "98765 43210", "098765 43210" or "91 9876543210": we add the +91.
module PhoneNumber
  FORMAT = /\A(?:\+91[6-9]\d{9}|\+(?!91)[1-9]\d{6,14})\z/

  module_function

  def normalize(raw)
    phone = raw.to_s.gsub(/[\s\-().]/, "")
    return nil if phone.empty?

    phone = "+#{phone[2..]}" if phone.start_with?("00")
    case phone
    when /\A0?([6-9]\d{9})\z/ then "+91#{$1}"
    when /\A91([6-9]\d{9})\z/ then "+91#{$1}"
    else phone
    end
  end

  def valid?(phone)
    FORMAT.match?(phone.to_s)
  end
end
