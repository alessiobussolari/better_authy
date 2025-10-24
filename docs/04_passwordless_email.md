# Phase 04: Passwordless Authentication (Email)

**Priority**: CRITICAL - Core Feature
**Estimated Time**: 5-7 days
**Dependencies**: Phase 01, 02, 03 (Foundation + Database)
**Rails Version**: 8.1+

## Overview

Implement email-based passwordless authentication using magic links and one-time codes. This is the core authentication mechanism for BetterAuthy.

## Goals

1. Implement PasswordlessService for challenge creation and verification
2. Generate magic links with secure tokens (UUID v4)
3. Implement one-time codes (6 digits) for email
4. Send authentication emails via ActionMailer
5. Verify tokens with single-use enforcement
6. Implement automatic challenge cleanup
7. Handle edge cases (expired tokens, invalid tokens, rate limiting)

## Architecture

```
Request Flow:
1. User enters email
2. PasswordlessService.request_challenge(email, delivery_method: 'email')
3. Generate secure token (UUID v4)
4. Hash token with HMAC-SHA256 for storage
5. Create PasswordlessChallenge record
6. Send email with magic link
7. User clicks link or enters code
8. PasswordlessService.verify_challenge(token)
9. Mark challenge as verified
10. Sign in user (create session)
```

## Implementation Checklist

### 1. PasswordlessService

Create `lib/better_authy/services/passwordless_service.rb`:

#### 1.1 Request Challenge Method

- [ ] Implement `request_challenge(email, delivery_method:, request:)`
  - [ ] Find or create user by email (case-insensitive)
  - [ ] Check rate limiting (per email + per IP)
  - [ ] Generate secure token (SecureRandom.uuid for magic links, 6-digit for codes)
  - [ ] Hash token with HMAC-SHA256
  - [ ] Create PasswordlessChallenge record
  - [ ] Set expiry (15 minutes from now)
  - [ ] Store request context (IP, User-Agent)
  - [ ] Send email via mailer
  - [ ] Return success/failure

```ruby
# Example structure:
module BetterAuthy
  module Services
    class PasswordlessService
      def self.request_challenge(email:, delivery_method: 'email', request: nil)
        # Normalize email
        email = email.to_s.strip.downcase

        # Rate limiting
        return { success: false, error: :rate_limited } if rate_limited?(email, request)

        # Find or create user
        user = user_class.find_or_initialize_by(email: email)
        return { success: false, error: :suspended } if user.persisted? && user.suspended?
        return { success: false, error: :locked } if user.persisted? && user.locked?

        user.save! unless user.persisted?

        # Generate token
        token = generate_token(delivery_method)
        token_digest = hash_token(token)

        # Create challenge
        challenge = user.passwordless_challenges.create!(
          token_digest: token_digest,
          delivery_method: delivery_method,
          expires_at: 15.minutes.from_now,
          request_ip: request&.remote_ip,
          request_user_agent: request&.user_agent
        )

        # Send email
        deliver_challenge(user, token, delivery_method)

        { success: true, user: user, challenge: challenge }
      end

      private

      def self.generate_token(delivery_method)
        case delivery_method
        when 'email'
          SecureRandom.uuid  # For magic links
        when 'code'
          SecureRandom.random_number(1_000_000).to_s.rjust(6, '0')  # 6-digit code
        end
      end

      def self.hash_token(token)
        # HMAC-SHA256 with pepper from credentials
        pepper = Rails.application.credentials.dig(:better_authy, :token_pepper) ||
                 Rails.application.secret_key_base
        OpenSSL::HMAC.hexdigest('SHA256', pepper, token)
      end

      def self.user_class
        BetterAuthy.configuration.user_class_name.constantize
      end

      # ... more methods
    end
  end
end
```

#### 1.2 Verify Challenge Method

- [ ] Implement `verify_challenge(token, request:)`
  - [ ] Hash token for lookup
  - [ ] Find challenge by token_digest
  - [ ] Check if already verified (single-use)
  - [ ] Check if expired
  - [ ] Mark as verified (set verified_at timestamp)
  - [ ] Return user for sign-in

```ruby
def self.verify_challenge(token:, request: nil)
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
  { success: true, user: challenge.user, challenge: challenge }
end
```

#### 1.3 Helper Methods

- [ ] `rate_limited?(email, request)` - Check RateLimiterService
- [ ] `deliver_challenge(user, token, method)` - Send via mailer
- [ ] `passwordless_challenge_class` - Get class from configuration
- [ ] `user_association` - Get association name from configuration

### 2. Mailer

Create `app/mailers/better_authy/passwordless_mailer.rb`:

#### 2.1 Magic Link Email

- [ ] Implement `magic_link(user, token)`
  - [ ] Generate magic link URL
  - [ ] Render HTML and text templates
  - [ ] Include security advice (don't forward, expires in 15 min)
  - [ ] Subject: "Sign in to [App Name]"

```ruby
module BetterAuthy
  class PasswordlessMailer < ApplicationMailer
    def magic_link(user, token, url_options: {})
      @user = user
      @magic_link_url = verify_passwordless_url(token: token, **url_options)
      @expires_in = "15 minutes"

      mail(
        to: @user.email,
        subject: t('better_authy.mailers.passwordless.magic_link.subject')
      )
    end

    def one_time_code(user, code)
      @user = user
      @code = code
      @expires_in = "15 minutes"

      mail(
        to: @user.email,
        subject: t('better_authy.mailers.passwordless.one_time_code.subject')
      )
    end
  end
end
```

#### 2.2 Email Templates

- [ ] Create `app/views/better_authy/passwordless_mailer/magic_link.html.erb`
  - [ ] Responsive HTML layout
  - [ ] Large, prominent button with magic link
  - [ ] Security warnings
  - [ ] Expiry notice

- [ ] Create `app/views/better_authy/passwordless_mailer/magic_link.text.erb`
  - [ ] Plain text version
  - [ ] Magic link as plain URL
  - [ ] Same security warnings

- [ ] Create templates for `one_time_code` (HTML and text)

### 3. Controller Integration

Create `app/controllers/better_authy/passwordless_controller.rb`:

#### 3.1 Request Action

- [ ] Implement `POST /auth/passwordless/request`
  - [ ] Accept email parameter
  - [ ] Call PasswordlessService.request_challenge
  - [ ] Handle errors (rate limiting, invalid email)
  - [ ] Render success message (don't reveal if user exists)

```ruby
module BetterAuthy
  class PasswordlessController < ApplicationController
    def request_challenge
      result = PasswordlessService.request_challenge(
        email: params[:email],
        delivery_method: params[:delivery_method] || 'email',
        request: request
      )

      if result[:success]
        # Don't reveal if user exists
        render json: {
          success: true,
          message: "Check your email for a sign-in link"
        }
      else
        render json: {
          success: false,
          error: error_message(result[:error])
        }, status: :unprocessable_entity
      end
    end

    def verify
      result = PasswordlessService.verify_challenge(
        token: params[:token],
        request: request
      )

      if result[:success]
        sign_in(result[:user])
        redirect_to after_sign_in_path, notice: "Signed in successfully"
      else
        redirect_to sign_in_path, alert: error_message(result[:error])
      end
    end

    private

    def error_message(error_key)
      t("better_authy.errors.passwordless.#{error_key}")
    end
  end
end
```

#### 3.2 Verify Action

- [ ] Implement `GET /auth/passwordless/verify?token=...`
  - [ ] Extract token from params
  - [ ] Call PasswordlessService.verify_challenge
  - [ ] Handle errors (expired, invalid, already used)
  - [ ] Sign in user on success
  - [ ] Redirect to after_sign_in_path

### 4. Routes

- [ ] Add routes to `config/routes.rb`:

```ruby
BetterAuthy::Engine.routes.draw do
  namespace :auth do
    namespace :passwordless do
      post :request, to: 'passwordless#request_challenge'
      get :verify, to: 'passwordless#verify'
    end
  end
end
```

### 5. Sign-In Helper (Phase 05 Integration)

Placeholder for now (will be implemented in Phase 05):

```ruby
module BetterAuthy
  module Authentication
    def sign_in(user)
      # Will be implemented in Phase 05
      # For now, just set session
      reset_session  # Session fixation protection
      session[:user_id] = user.id
      session[:authenticated_at] = Time.current.to_i

      # Update user activity
      user.update!(
        last_sign_in_at: Time.current,
        last_sign_in_ip: request.remote_ip,
        sign_in_count: user.sign_in_count + 1
      )
    end
  end
end
```

### 6. Automatic Cleanup Job

Create `app/jobs/better_authy/cleanup_passwordless_challenges_job.rb`:

- [ ] Delete expired challenges (expires_at < now)
- [ ] Delete old verified challenges (verified_at < 24 hours ago)
- [ ] Schedule to run hourly

```ruby
module BetterAuthy
  class CleanupPasswordlessChallengesJob < ApplicationJob
    queue_as :default

    def perform
      challenge_class = BetterAuthy.configuration
        .passwordless_challenge_class_name.constantize

      # Delete expired
      expired_count = challenge_class
        .where('expires_at < ?', Time.current)
        .delete_all

      # Delete old verified (keep for 24 hours for audit purposes)
      verified_count = challenge_class
        .where('verified_at < ?', 24.hours.ago)
        .delete_all

      Rails.logger.info(
        "Cleaned up #{expired_count} expired and #{verified_count} old " \
        "passwordless challenges"
      )
    end
  end
end
```

### 7. Configuration Options

Add to initializer:

```ruby
BetterAuthy.configure do |config|
  # Passwordless settings
  config.passwordless_email_enabled = true
  config.passwordless_token_expiry = 15.minutes
  config.passwordless_rate_limit = 5  # Per 15 minutes per email
  config.passwordless_rate_limit_ip = 10  # Per 15 minutes per IP
end
```

## Testing Checklist

### Unit Tests

- [ ] Test PasswordlessService.request_challenge
  - [ ] With new user (creates user)
  - [ ] With existing user
  - [ ] With suspended user (returns error)
  - [ ] With locked user (returns error)
  - [ ] With rate limited email (returns error)
  - [ ] With rate limited IP (returns error)
  - [ ] Token generation (UUID format for magic links, 6 digits for codes)
  - [ ] Token hashing (HMAC-SHA256)
  - [ ] Challenge expiry (15 minutes)

- [ ] Test PasswordlessService.verify_challenge
  - [ ] With valid token (returns user)
  - [ ] With invalid token (returns error)
  - [ ] With expired token (returns error)
  - [ ] With already used token (returns error)
  - [ ] Marks challenge as verified (sets verified_at)

- [ ] Test mailer
  - [ ] Magic link email sent
  - [ ] One-time code email sent
  - [ ] Email contains correct token
  - [ ] Email has HTML and text versions

### Integration Tests

- [ ] Test full authentication flow
  - [ ] User requests magic link
  - [ ] Email is sent
  - [ ] User clicks magic link
  - [ ] User is signed in
  - [ ] Session is created
  - [ ] User activity is tracked

- [ ] Test error handling
  - [ ] Expired token shows error
  - [ ] Invalid token shows error
  - [ ] Rate limited request shows error
  - [ ] Suspended user cannot sign in

### Controller Tests

- [ ] Test PasswordlessController#request_challenge
  - [ ] Returns success for valid email
  - [ ] Returns error for rate limited
  - [ ] Doesn't reveal if user exists

- [ ] Test PasswordlessController#verify
  - [ ] Signs in user for valid token
  - [ ] Shows error for invalid token
  - [ ] Redirects appropriately

### Cleanup Job Tests

- [ ] Test CleanupPasswordlessChallengesJob
  - [ ] Deletes expired challenges
  - [ ] Deletes old verified challenges (> 24 hours)
  - [ ] Doesn't delete recent challenges

## Acceptance Criteria

- [ ] User can request magic link via email
- [ ] User receives email with working magic link
- [ ] User can click magic link and sign in
- [ ] User can request 6-digit code via email
- [ ] User can enter code and sign in
- [ ] Tokens expire after 15 minutes
- [ ] Tokens are single-use (cannot be reused)
- [ ] Rate limiting prevents brute force
- [ ] Cleanup job runs hourly and removes old challenges
- [ ] All tests pass (100% coverage)
- [ ] Email templates are responsive and accessible

## Testing Commands

```bash
# Unit tests
bundle exec rake test TEST=test/services/passwordless_service_test.rb
bundle exec rake test TEST=test/mailers/passwordless_mailer_test.rb

# Integration tests
bundle exec rake test TEST=test/integration/passwordless_authentication_test.rb

# Manual testing
rails console
> user = User.create!(email: 'test@example.com')
> result = BetterAuthy::Services::PasswordlessService.request_challenge(
    email: 'test@example.com',
    delivery_method: 'email'
  )
> result[:success]  # => true
> # Check email in letter_opener or logs for magic link
> # Copy token from URL
> verify_result = BetterAuthy::Services::PasswordlessService.verify_challenge(
    token: 'token-from-email'
  )
> verify_result[:success]  # => true
> verify_result[:user]  # => User instance
```


---

## TDD Approach (MANDATORY)

**This phase MUST be implemented using Test-Driven Development (TDD).**

### TDD Cycle

1. **Write failing test first** (RED)
2. **Implement minimum code** to pass (GREEN)
3. **Refactor** while keeping tests green (REFACTOR)

### Test Requirements

- [ ] All tests written BEFORE implementation
- [ ] Unit tests for all service methods
- [ ] Integration tests for complete flows
- [ ] Controller/request tests for endpoints
- [ ] Edge cases and error handling tested
- [ ] 100% code coverage for this phase

### Testing in Dummy App

**Location**: `test/dummy/`

The dummy app is a real Rails 8.1 application used for testing the engine.

#### Before implementing:
```bash
cd test/dummy
bundle exec rails db:migrate  # Run migrations
bundle exec rails console     # Verify setup
```

#### During development:
```bash
# Run tests continuously
bundle exec rake test

# Test manually in dummy app
cd test/dummy && rails server
# Visit http://localhost:3000/auth/...
```

#### After implementing:
```bash
# Verify all tests pass
bundle exec rake test

# Manual verification in dummy app
cd test/dummy && rails console
# Test the feature interactively
```

### Test Files to Create

For this phase, create tests in:
- `test/lib/better_authy/` - Unit tests for services/utilities
- `test/models/` - Model tests
- `test/controllers/better_authy/` - Controller tests
- `test/integration/` - Full flow integration tests
- `test/fixtures/` - Test data

### Coverage Target

**100% code coverage required** before moving to next phase.

```bash
# Run with coverage report
COVERAGE=true bundle exec rake test
open coverage/index.html
```

See [TDD_GUIDELINES.md](./TDD_GUIDELINES.md) for complete TDD practices.

## Next Steps

After completing this phase:
1. Proceed to [Phase 05: Session Management & Security](./05_session_management.md)
2. Implement proper session management with fixation protection
3. Add current_user helper and authentication filters

## Notes

- Session fixation protection (reset_session) is CRITICAL - implement in Phase 05
- Magic links should work in email clients and browsers
- Consider adding unsubscribe link for authentication emails (compliance)
- Test with various email clients (Gmail, Outlook, Apple Mail)
- Consider adding browser fingerprinting for additional security (Phase 09)

## References

- features.md lines 1651-1678 (Passwordless Authentication)
- features.md lines 2139-2608 (Email System & Mailers)
- features.md lines 6310-6354 (Phase 2: Passwordless Email implementation)
