require_relative "boot"
require "rails"
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "action_controller/railtie"
require "action_mailer/railtie"
Bundler.require(*Rails.groups)

module PortfolioRebalancer
  class Application < Rails::Application
    config.load_defaults 8.1
    config.api_only = true
    config.autoload_lib(ignore: %w[tasks])

    config.active_job.queue_adapter = :sidekiq

    # structure.sql preserves JSONB column types and GIN indexes that schema.rb can't express
    config.active_record.schema_format = :sql

    config.time_zone = "UTC"
    config.active_record.default_timezone = :utc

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
