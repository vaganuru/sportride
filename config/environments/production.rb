require "active_support/core_ext/integer/time"

Rails.application.configure do
  config.enable_reloading = false
  config.eager_load = true
  config.consider_all_requests_local = false
  config.action_controller.perform_caching = true

  # SECRET_KEY_BASE comes from the environment (a Cloudflare secret).
  config.require_master_key = false
  config.secret_key_base = ENV["SECRET_KEY_BASE"] if ENV["SECRET_KEY_BASE"].present?

  # Serve the precompiled assets from the container; Cloudflare caches them at the edge.
  config.public_file_server.enabled = true
  config.public_file_server.headers = { "cache-control" => "public, max-age=#{1.year.to_i}" }

  # Cloudflare terminates TLS and forwards plain HTTP to the container.
  config.assume_ssl = true
  config.force_ssl = true
  config.ssl_options = { redirect: { exclude: ->(request) { request.path == "/up" } } }

  config.log_tags = [ :request_id ]
  config.logger = ActiveSupport::TaggedLogging.logger(STDOUT)
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")
  config.silence_healthcheck_path = "/up"

  config.active_support.report_deprecations = false
  config.active_job.queue_adapter = :async
  config.active_record.dump_schema_after_migration = false
  config.active_record.attributes_for_inspect = [ :id ]

  # Optional: restrict accepted hosts, e.g. APP_HOST=thumpnation.example.com
  if ENV["APP_HOST"].present?
    config.hosts << ENV["APP_HOST"]
    config.hosts << "localhost" # container health check
    config.host_authorization = { exclude: ->(request) { request.path == "/up" } }
    config.action_cable.allowed_request_origins = [ "https://#{ENV['APP_HOST']}" ]
  end
  config.active_storage.service = ENV.fetch("ACTIVE_STORAGE_SERVICE", "database").to_sym
end
