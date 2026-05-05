class RebalancingSuggestion < ApplicationRecord
  belongs_to :portfolio

  STATUSES = %w[pending accepted rejected executed expired].freeze

  validates :current_allocation, presence: true
  validates :target_allocation,  presence: true
  validates :suggested_trades,   presence: true
  validates :status,             inclusion: { in: STATUSES }
  validates :drift,              numericality: { greater_than_or_equal_to: 0 }, allow_nil: true

  scope :pending,  -> { where(status: "pending") }
  scope :accepted, -> { where(status: "accepted") }
  scope :recent,   -> { order(created_at: :desc) }

  before_create :set_expiry

  def expired?
    expires_at.present? && expires_at < Time.current
  end

  def accept!
    update!(status: "accepted")
  end

  def reject!
    update!(status: "rejected")
  end

  def execute!
    update!(status: "executed")
    portfolio.update!(last_rebalanced_at: Time.current, status: "active")
  end

  def total_trade_value
    Array(suggested_trades).sum { |t| t["estimated_cost"].to_f }
  end

  private

  def set_expiry
    self.expires_at ||= 24.hours.from_now
  end
end
