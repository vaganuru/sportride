# Keep secrets and personal details out of the logs. Each entry is a partial match on the parameter name.
Rails.application.config.filter_parameters += [
  :passw, :email, :secret, :token, :_key, :crypt, :salt, :certificate, :otp, :ssn, :cvv, :cvc,
  # Contact details and emergency contacts
  :phone, :emergency, :contact_name,
  # Health details
  :blood_group, :allergies, :medical,
  # Insurance details
  :nominee, :own_insurer, :policy,
  # Private notes and crew messages
  :body, :notes, :comment_
]
