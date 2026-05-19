class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class

  scope :recent, -> { order(created_at: :desc) }
  scope :active, -> { where(status: "active") }
end
