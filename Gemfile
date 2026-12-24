source "https://rubygems.org"

ruby ">= 3.2.0"

# Core
gem "rails", "~> 8.1.0"
gem "propshaft"                 # asset pipeline
gem "sqlite3", ">= 2.1"         # development and test database
gem "puma", ">= 5.0"
gem "bcrypt", "~> 3.1.7"        # has_secure_password
gem "bootsnap", require: false
gem "json", "~> 2.9"            # json 3.x drops options Rails 8.0's JSON encoder still passes
gem "tzinfo-data", platforms: %i[ windows jruby ]

# Frontend: Hotwire + React islands bundled by esbuild, Tailwind via npm
gem "jsbundling-rails"
gem "cssbundling-rails"
gem "turbo-rails"
gem "stimulus-rails"

group :production do
  gem "pg", "~> 1.5"            # PostgreSQL in production (DATABASE_URL)
  gem "aws-sdk-s3", require: false # Cloudflare R2 photo storage (ACTIVE_STORAGE_SERVICE=r2)
end

group :development, :test do
  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"
  gem "brakeman", require: false
  gem "rubocop-rails-omakase", require: false
end

group :development do
  gem "web-console"
end

# UPI QR code on the payment box (scan with any UPI app)
gem "rqrcode", "~> 2.2"

# CSV export of tester feedback (csv leaves the default gems in Ruby 3.4)
gem "csv"
