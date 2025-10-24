# frozen_string_literal: true

require "bcrypt"
require "securerandom"

module BetterAuthy
  # Password and secret hashing utilities using bcrypt
  #
  # Provides secure hashing for password-like secrets that need
  # computational expense (OTP recovery codes, passwords, etc.)
  #
  # Uses bcrypt with cost factor 12 (production) or 4 (test)
  #
  # @example Hash a recovery code
  #   code = PasswordHasher.generate_recovery_code
  #   digest = PasswordHasher.hash_secret(code)
  #   # Store digest in database, show code to user once
  #
  # @example Verify a recovery code
  #   PasswordHasher.verify_secret(user_code, stored_digest)
  #   # => true/false
  module PasswordHasher
    class << self
      # Hash a secret using bcrypt
      #
      # @param secret [String] Raw secret to hash (password, recovery code, etc.)
      # @return [String] bcrypt hash
      #
      # @example
      #   PasswordHasher.hash_secret("ABC123DEF")
      #   # => "$2a$12$..."
      def hash_secret(secret)
        BCrypt::Password.create(secret, cost: cost_factor)
      end

      # Verify secret matches stored bcrypt hash
      #
      # Uses constant-time comparison (built into bcrypt)
      #
      # @param secret [String] Raw secret from user
      # @param secret_digest [String] Stored bcrypt hash
      # @return [Boolean] true if secret matches
      #
      # @example
      #   PasswordHasher.verify_secret("ABC123DEF", "$2a$12$...")
      #   # => true
      def verify_secret(secret, secret_digest)
        return false if secret.nil? || secret_digest.nil?

        BCrypt::Password.new(secret_digest) == secret
      rescue BCrypt::Errors::InvalidHash
        false
      end

      # Generate secure recovery code (8 alphanumeric characters, uppercase)
      #
      # @return [String] Recovery code (e.g., "A1B2C3D4")
      #
      # @example
      #   PasswordHasher.generate_recovery_code
      #   # => "X7K9M2P5"
      def generate_recovery_code
        SecureRandom.alphanumeric(8).upcase
      end

      # Get bcrypt cost factor
      #
      # Returns 12 for production (secure but slower)
      # Returns 4 for test (faster but less secure)
      #
      # @return [Integer] Cost factor (4-31)
      def cost_factor
        if defined?(Rails) && Rails.env.test?
          4  # Lower cost in tests for speed
        else
          12  # Standard cost for production
        end
      end
    end
  end
end
