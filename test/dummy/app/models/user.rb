# frozen_string_literal: true

class User < ApplicationRecord
  has_many :user_passwordless_challenges, dependent: :destroy

  validates :email, presence: true, uniqueness: { case_sensitive: false }

  def suspended?
    suspended_at.present?
  end

  def locked?
    locked_at.present?
  end
end
