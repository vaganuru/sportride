# The sample accounts (…@sportride.test) were created with a password that is visible in the public
# code. On the live site, give them the password from DEMO_PASSWORD (set on Render) or, if that isn't
# set, a random one, and sign them out everywhere. The accounts and their data stay for testing.
class SecureSampleAccounts < ActiveRecord::Migration[8.0]
  def up
    return unless Rails.env.production?

    password = ENV["DEMO_PASSWORD"].presence || SecureRandom.base58(24)
    User.where("email_address LIKE ?", "%@sportride.test").find_each do |user|
      user.update_columns(password_digest: BCrypt::Password.create(password), updated_at: Time.current)
      user.sessions.delete_all
    end
  end

  def down; end
end
