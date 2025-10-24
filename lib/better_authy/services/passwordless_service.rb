# frozen_string_literal: true

module BetterAuthy
  module Services
    # Service for handling passwordless authentication via email/code
    #
    # This service manages the creation and verification of passwordless challenges,
    # including magic links (UUID tokens) and one-time codes (6-digit numeric codes).
    #
    # @example Request a magic link
    #   result = PasswordlessService.request_challenge(
    #     email: "user@example.com",
    #     delivery_method: "email",
    #     request: request
    #   )
    #   if result[:success]
    #     # Email sent with magic link
    #   end
    #
    # @example Verify a token
    #   result = PasswordlessService.verify_challenge(token: params[:token])
    #   if result[:success]
    #     sign_in(result[:user])
    #   end
    class PasswordlessService
      class << self
        # Request a new passwordless challenge
        #
        # @param email [String] the user's email address
        # @param delivery_method [String] "email" for magic link, "code" for 6-digit code
        # @param request [ActionDispatch::Request, nil] the HTTP request object for tracking IP/user agent
        # @return [Hash] result with :success, :user, :challenge, :token keys
        def request_challenge(email:, delivery_method: "email", request: nil)
          # Normalize email
          email = email.to_s.strip.downcase

          # Find or create user
          user = user_class.find_or_initialize_by(email: email)

          # Check if user is suspended or locked
          if user.persisted? && user.respond_to?(:suspended?) && user.suspended?
            return { success: false, error: :suspended }
          end

          if user.persisted? && user.respond_to?(:locked?) && user.locked?
            return { success: false, error: :locked }
          end

          # Save user if new
          user.save! unless user.persisted?

          # Generate token
          token = generate_token(delivery_method)
          token_digest = hash_token(token)

          # Create challenge
          challenge = passwordless_challenge_class.create!(
            user_association => user,
            token_digest: token_digest,
            delivery_method: delivery_method,
            expires_at: expiry_time,
            request_ip: request&.remote_ip,
            request_user_agent: request&.user_agent
          )

          # Send via mailer
          deliver_challenge(user, token, delivery_method)

          { success: true, user: user, challenge: challenge, token: token }
        end

        # Verify a passwordless challenge token
        #
        # @param token [String] the token to verify (UUID or 6-digit code)
        # @param request [ActionDispatch::Request, nil] the HTTP request object
        # @return [Hash] result with :success, :user, :challenge keys or :error
        def verify_challenge(token:, request: nil)
          token_digest = hash_token(token)

          challenge = passwordless_challenge_class
            .includes(user_association)
            .find_by(token_digest: token_digest)

          return { success: false, error: :invalid_token } unless challenge
          return { success: false, error: :already_used } if challenge.verified_at.present?
          return { success: false, error: :expired } if challenge.expires_at < Time.current

          # Mark as verified
          challenge.update!(verified_at: Time.current)

          # Return user for sign-in
          { success: true, user: challenge.public_send(user_association), challenge: challenge }
        end

        private

        # Generate a token based on delivery method
        #
        # Uses TokenHasher for generation
        #
        # @param delivery_method [String] "email" or "code"
        # @return [String] generated token
        def generate_token(delivery_method)
          case delivery_method
          when "email"
            BetterAuthy::TokenHasher.generate_token(format: :uuid)
          when "code"
            BetterAuthy::TokenHasher.generate_code
          else
            raise ArgumentError, "Invalid delivery_method: #{delivery_method}"
          end
        end

        # Hash a token using TokenHasher
        #
        # @param token [String] the plaintext token
        # @return [String] hexadecimal digest (64 characters)
        def hash_token(token)
          BetterAuthy::TokenHasher.hash_token(token)
        end

        # Get the expiry time for challenges (15 minutes from now)
        #
        # @return [Time] the expiry timestamp
        def expiry_time
          15.minutes.from_now
        end

        # Get the configured user class
        #
        # @return [Class] the user model class
        def user_class
          BetterAuthy.configuration.user_class_name.constantize
        end

        # Get the configured passwordless challenge class
        #
        # @return [Class] the passwordless challenge model class
        def passwordless_challenge_class
          BetterAuthy.configuration.passwordless_challenge_class_name.constantize
        end

        # Get the user association name for the challenge model
        #
        # @return [Symbol] the association name (e.g., :user, :admin)
        def user_association
          BetterAuthy.configuration.user_class_name.underscore.to_sym
        end

        # Deliver the challenge via email
        #
        # @param user [ActiveRecord::Base] the user
        # @param token [String] the generated token
        # @param delivery_method [String] "email" or "code"
        def deliver_challenge(user, token, delivery_method)
          return unless defined?(BetterAuthy::PasswordlessMailer)

          case delivery_method
          when "email"
            BetterAuthy::PasswordlessMailer.magic_link(user, token).deliver_later
          when "code"
            BetterAuthy::PasswordlessMailer.one_time_code(user, token).deliver_later
          end
        end
      end
    end
  end
end
