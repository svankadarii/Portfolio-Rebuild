require_relative "boot"
require "rails"
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "action_controller/railtie"
require "action_mailer/railtie"
require Bundler.require(*Rails.groups)

module PortfolioRebalancer
  class Application < Rails::Application
    config.load_defaults 7.1
    config.api_only = true

    # Use Sidekiq for background jobs
    config.active_job.queue_adapter = :sidekiq

    # Allow JSONB column type to be used in schemas
    config.active_record.schema_format = :sql

    # Timezone — important for tax year calculations
    config.time_zone = "UTC"
    config.active_record.default_timezone = :utc

    # CORS and middleware
    config.middleware.insert_before 0, Rack::Cors do
      allow do
        origins ENV.fetch("ALLOWED_ORIGINS", "http://localhost:3001").split(",")
        resource "*",
          headers: :any,
          methods: [:get, :post, :put, :patch, :delete, :options, :head],
          expose: ["Authorization"]
      end
    end

    config.middleware.use Rack::Attack
  end
end
