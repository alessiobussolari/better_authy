# frozen_string_literal: true

require "securerandom"
require "openssl"
require "rack/utils"

module BetterAuthy
  # Token hashing utilities using HMAC-SHA256
  #
  # Provides secure token generation, hashing, and verification
  # for lookup tokens (passwordless, remember-me, etc.)
  #
  # @example Generate and hash a token
  #   token = TokenHasher.generate_token(format: :uuid)
  #   digest = TokenHasher.hash_token(token)
  #   # Store digest in database, send token to user
  #
  # @example Verify a token
  #   TokenHasher.verify_token(user_token, stored_digest)
  #   # => true/false
  module TokenHasher
    class << self
      # Hash token for database storage using HMAC-SHA256
      #
      # @param token [String] Raw token to hash
      # @return [String] Hex-encoded HMAC-SHA256 hash (64 characters)
      def hash_token(token)
        OpenSSL::HMAC.hexdigest("SHA256", pepper, token)
      end

      # Verify token matches stored digest using constant-time comparison
      #
      # @param token [String] Raw token from user
      # @param token_digest [String] Stored hash from database
      # @return [Boolean] true if token matches
      def verify_token(token, token_digest)
        return false if token.nil? || token_digest.nil?

        computed_digest = hash_token(token)
        Rack::Utils.secure_compare(computed_digest, token_digest)
      end

      # Generate secure random token in various formats
      #
      # @param format [Symbol] Token format (:uuid, :hex, :alphanumeric)
      # @param length [Integer] Length for hex/alphanumeric formats
      # @return [String] Generated token
      #
      # @example Generate UUID (default)
      #   TokenHasher.generate_token
      #   # => "a1b2c3d4-e5f6-7890-abcd-ef1234567890"
      #
      # @example Generate hex token
      #   TokenHasher.generate_token(format: :hex, length: 16)
      #   # => "4f3d2a1b8c9e7f6g" (32 characters, 16 bytes)
      #
      # @example Generate alphanumeric token
      #   TokenHasher.generate_token(format: :alphanumeric, length: 32)
      #   # => "Abc123Def456..." (32 characters)
      def generate_token(format: :uuid, length: 32)
        case format
        when :uuid
          SecureRandom.uuid
        when :hex
          SecureRandom.hex(length)
        when :alphanumeric
          SecureRandom.alphanumeric(length)
        else
          raise ArgumentError, "Invalid format: #{format}. Use :uuid, :hex, or :alphanumeric"
        end
      end

      # Generate 6-digit numeric code for one-time use
      #
      # @return [String] 6-digit code (zero-padded)
      #
      # @example
      #   TokenHasher.generate_code
      #   # => "042857"
      def generate_code
        SecureRandom.random_number(1_000_000).to_s.rjust(6, "0")
      end

      # Get pepper for token hashing from Rails credentials
      #
      # Falls back to secret_key_base if not configured
      #
      # @return [String] Pepper value
      def pepper
        if defined?(Rails) && Rails.application
          @pepper ||= Rails.application.credentials.dig(:better_authy, :token_pepper) ||
                      Rails.application.secret_key_base
        else
          # Fallback for testing without Rails
          @pepper ||= "test-secret-key-base-for-token-hashing"
        end
      end

      # Reset memoized pepper (useful for testing)
      #
      # @api private
      def reset_pepper!
        @pepper = nil
      end
    end
  end
end
