class User < ApplicationRecord
  has_secure_password

  has_many :portfolios, dependent: :destroy

  # Tax events are reached via holdings which belong to portfolios
  has_many :holdings,  through: :portfolios
  has_many :tax_events, through: :holdings

  VALID_EMAIL_REGEX = /\A[^@\s]+@[^@\s]+\z/

  validates :email,
            presence: true,
            uniqueness: { case_sensitive: false },
            format: { with: VALID_EMAIL_REGEX }

  validates :password,
            length: { minimum: 8 },
            if: -> { new_record? || !password.nil? }

  validates :country_of_residence,
            inclusion: { in: %w[CA US GB AU NZ], message: "not supported yet" },
            allow_nil: true

  before_save { self.email = email.downcase.strip }

  def full_name
    [first_name, last_name].compact.join(" ")
  end
end
