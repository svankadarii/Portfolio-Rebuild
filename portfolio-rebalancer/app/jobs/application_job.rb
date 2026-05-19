class ApplicationJob < ActiveJob::Base
  discard_on ArgumentError
end
