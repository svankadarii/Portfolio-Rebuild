class ApplicationJob < ActiveJob::Base
  # Sidekiq retry semantics: discard jobs that raise ArgumentError (bad input)
  discard_on ArgumentError
end
