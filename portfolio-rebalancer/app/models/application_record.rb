class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class

  # Centralise common scopes used across multiple models
  scope :recent,  -> { order(created_at: :desc) }
  scope :active,  -> { where(status: "active") }
end
