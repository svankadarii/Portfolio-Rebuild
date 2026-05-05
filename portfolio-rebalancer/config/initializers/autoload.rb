# Make lib/ autoloaded in all environments
Rails.application.config.autoload_lib(ignore: %w[tasks])
