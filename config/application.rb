require_relative "boot"

require "rails"
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "active_storage/engine"
require "action_controller/railtie"
require "action_view/railtie"
require "action_cable/engine"
require "rails/test_unit/railtie"

Bundler.require(*Rails.groups)

# lib/ on the load path so Active Storage can find lib/active_storage/service/database_service.rb
$LOAD_PATH.unshift(File.expand_path("../lib", __dir__))

module Thumpnation
  class Application < Rails::Application
    config.load_defaults 8.0

    config.autoload_lib(ignore: %w[assets tasks active_storage])

    config.time_zone = "Europe/Berlin"
    config.generators.system_tests = nil

    # Languages: English; India: Hindi, Telugu, Tamil, Kannada, Marathi; Europe: German, Italian, French, Spanish. Missing keys fall back to English.
    config.i18n.available_locales = %i[en hi te ta kn mr de it fr es]
    config.i18n.default_locale = :en
    config.i18n.fallbacks = [ :en ]

    # Photos are streamed through Rails, so any storage service works without public URLs.
    config.active_storage.resolve_model_to_route = :rails_storage_proxy
    # No image library in the container: keep originals, skip analysis and variants.
    config.active_storage.variant_processor = :disabled
    config.active_storage.analyzers = []
    config.active_storage.previewers = []
  end
end
