# frozen_string_literal: true

class UserPasswordlessChallenge < ApplicationRecord
  belongs_to :user

  validates :token_digest, presence: true, uniqueness: true
  validates :delivery_method, presence: true, inclusion: { in: %w[email code] }
  validates :expires_at, presence: true

  scope :expired, -> { where("expires_at < ?", Time.current) }
  scope :verified, -> { where.not(verified_at: nil) }
  scope :unverified, -> { where(verified_at: nil) }

  def expired?
    expires_at < Time.current
  end

  def verified?
    verified_at.present?
  end
end
