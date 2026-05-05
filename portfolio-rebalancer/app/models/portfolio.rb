class Portfolio < ApplicationRecord
  belongs_to :user
  has_many :holdings,               dependent: :destroy
  has_many :rebalancing_suggestions, dependent: :destroy
  has_many :tax_events,             through: :holdings

  STATUSES   = %w[active archived rebalancing].freeze
  CURRENCIES = %w[CAD USD].freeze

  validates :name,              presence: true, length: { maximum: 100 }
  validates :status,            inclusion: { in: STATUSES }
  validates :currency,          inclusion: { in: CURRENCIES }
  validates :total_value,       numericality: { greater_than_or_equal_to: 0 }
  validates :rebalance_threshold, numericality: { greater_than: 0, less_than_or_equal_to: 50 }
  validates :target_allocation, presence: true

  validate :target_allocation_sums_to_100

  scope :for_user,  ->(user_id) { where(user_id: user_id) }
  scope :rebalancing_needed, -> {
    joins(:holdings)
      .where(status: "active")
      .where("portfolios.last_rebalanced_at < ?", 30.days.ago)
      .distinct
  }

  def total_market_value
    holdings.sum { |h| h.quantity * h.current_price }
  end

  def refresh_total_value!
    update!(total_value: total_market_value)
  end

  private

  def target_allocation_sums_to_100
    return if target_allocation.blank?

    total = target_allocation.values.map(&:to_f).sum
    # Allow a small floating-point tolerance
    unless (total - 100.0).abs < 0.01
      errors.add(:target_allocation, "must sum to 100 (got #{total.round(2)})")
    end
  end
end
