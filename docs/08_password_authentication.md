# Phase 08: Password Authentication (Hybrid Mode)

**Priority**: MEDIUM - Optional Feature
**Estimated Time**: 3-4 days
**Dependencies**: Phase 04 (Passwordless Email), Phase 07 (SMS - optional)
**Rails Version**: 8.1+

## Overview

Add traditional password authentication as an optional feature, enabling hybrid mode where users can choose between passwordless and password-based authentication. This is useful for:
- Migration from Devise or other password-based systems
- Enterprise requirements
- User preference

## Goals

1. Add password generator to add `password_digest` column
2. Implement PasswordService for password operations
3. Add password reset flow
4. Implement password breach detection (HaveIBeenPwned integration)
5. Support hybrid mode (password + passwordless coexist)
6. Add password strength validation

## Implementation Checklist

### 1. Password Generator

Create `lib/generators/better_authy/add_password_generator.rb`:

```ruby
module BetterAuthy
  module Generators
    class AddPasswordGenerator < Rails::Generators::Base
      include Rails::Generators::Migration
      source_root File.expand_path("templates", __dir__)

      def self.next_migration_number(dirname)
        Time.now.utc.strftime("%Y%m%d%H%M%S")
      end

      def create_migration
        migration_template "add_password_to_users.rb.tt",
          "db/migrate/add_password_to_#{user_table_name}.rb"
      end

      def show_instructions
        say "Password authentication added!", :green
        say ""
        say "Add has_secure_password to your User model:"
        say "  has_secure_password validations: false"
        say ""
        say "Enable in initializer:"
        say "  config.password_enabled = true"
      end

      private

      def user_table_name
        BetterAuthy.configuration.user_table_name
      end
    end
  end
end
```

**Migration Template**:

```ruby
class AddPasswordTo<%= user_class_name.pluralize %> < ActiveRecord::Migration[8.1]
  def change
    add_column :<%= user_table_name %>, :password_digest, :string
    add_column :<%= user_table_name %>, :password_changed_at, :datetime
    add_column :<%= user_table_name %>, :password_reset_token_digest, :string
    add_column :<%= user_table_name %>, :password_reset_sent_at, :datetime

    add_index :<%= user_table_name %>, :password_reset_token_digest, unique: true
  end
end
```

### 2. Update User Model

Add `has_secure_password` and password validations:

```ruby
class <%= user_class_name %> < ApplicationRecord
  include BetterAuthy::Authenticatable

  # Password authentication (optional - only if password_digest column exists)
  if column_names.include?('password_digest')
    has_secure_password validations: false

    validates :password,
              length: { minimum: 8, maximum: 128 },
              if: :password_required?

    validates :password,
              confirmation: true,
              if: :password_required?

    validate :password_complexity, if: :password_required?
    validate :password_not_breached, if: :password_required? && :check_breach?
  end

  private

  def password_required?
    password_digest.blank? || password.present?
  end

  def check_breach?
    BetterAuthy.configuration.password_breach_detection_enabled
  end

  def password_complexity
    return if password.blank?

    # At least one lowercase, one uppercase, one digit
    rules = [
      [/[a-z]/, "must contain at least one lowercase letter"],
      [/[A-Z]/, "must contain at least one uppercase letter"],
      [/\d/, "must contain at least one digit"]
    ]

    rules.each do |regex, message|
      errors.add(:password, message) unless password.match?(regex)
    end
  end

  def password_not_breached
    return if password.blank?

    if BetterAuthy::Services::PasswordBreachService.breached?(password)
      errors.add(:password, "has been found in a data breach. Please choose a different password.")
    end
  end
end
```

### 3. PasswordService

Create `lib/better_authy/services/password_service.rb`:

```ruby
module BetterAuthy
  module Services
    class PasswordService
      # Authenticate with email and password
      def self.authenticate(email:, password:, request: nil)
        return { success: false, error: :password_not_enabled } unless enabled?

        email = email.to_s.strip.downcase
        user = user_class.find_by(email: email)

        return { success: false, error: :invalid_credentials } unless user
        return { success: false, error: :suspended } if user.suspended?
        return { success: false, error: :locked } if user.locked?
        return { success: false, error: :no_password } if user.password_digest.blank?

        # Rate limiting
        identifier = "#{email}:#{request&.remote_ip}"
        if rate_limited?(identifier, 'password_auth')
          return { success: false, error: :rate_limited }
        end

        # Authenticate
        unless user.authenticate(password)
          track_failed_attempt(identifier)
          return { success: false, error: :invalid_credentials }
        end

        # Success
        { success: true, user: user }
      end

      # Request password reset
      def self.request_reset(email:, request: nil)
        return { success: false, error: :password_not_enabled } unless enabled?

        email = email.to_s.strip.downcase
        user = user_class.find_by(email: email)

        # Don't reveal if user exists
        return { success: true } unless user

        # Rate limiting
        if rate_limited?(email, 'password_reset')
          return { success: false, error: :rate_limited }
        end

        # Generate reset token
        token = BetterAuthy::TokenHasher.generate_token(format: :hex, length: 32)
        token_digest = BetterAuthy::TokenHasher.hash_token(token)

        user.update!(
          password_reset_token_digest: token_digest,
          password_reset_sent_at: Time.current
        )

        # Send email
        BetterAuthy::PasswordMailer.reset_password(user, token).deliver_later

        { success: true, user: user }
      end

      # Reset password with token
      def self.reset_password(token:, password:, password_confirmation:, request: nil)
        return { success: false, error: :password_not_enabled } unless enabled?

        token_digest = BetterAuthy::TokenHasher.hash_token(token)
        user = user_class.find_by(password_reset_token_digest: token_digest)

        return { success: false, error: :invalid_token } unless user

        # Check expiration (4 hours)
        if user.password_reset_sent_at < 4.hours.ago
          return { success: false, error: :token_expired }
        end

        # Update password
        user.password = password
        user.password_confirmation = password_confirmation

        if user.save
          # Clear reset token
          user.update_columns(
            password_reset_token_digest: nil,
            password_reset_sent_at: nil,
            password_changed_at: Time.current
          )

          # Notify user
          BetterAuthy::PasswordMailer.password_changed(user).deliver_later

          { success: true, user: user }
        else
          { success: false, error: :invalid_password, errors: user.errors }
        end
      end

      private

      def self.enabled?
        BetterAuthy.configuration.password_enabled
      end

      def self.user_class
        BetterAuthy.configuration.user_class_name.constantize
      end

      def self.rate_limited?(identifier, action)
        BetterAuthy::Services::RateLimiterService.limited?(
          identifier: identifier,
          action: action
        )
      end

      def self.track_failed_attempt(identifier)
        BetterAuthy::Services::RateLimiterService.increment(
          identifier: identifier,
          action: 'password_auth'
        )
      end
    end
  end
end
```

### 4. Password Breach Detection Service

Create `lib/better_authy/services/password_breach_service.rb`:

```ruby
require 'digest/sha1'
require 'net/http'

module BetterAuthy
  module Services
    class PasswordBreachService
      HIBP_API_URL = 'https://api.pwnedpasswords.com/range/'.freeze

      # Check if password has been breached using HaveIBeenPwned API
      # Uses k-anonymity model (only sends first 5 chars of hash)
      def self.breached?(password)
        return false unless BetterAuthy.configuration.password_breach_detection_enabled

        sha1 = Digest::SHA1.hexdigest(password).upcase
        prefix = sha1[0..4]
        suffix = sha1[5..-1]

        response = fetch_hashes(prefix)
        return false unless response

        # Check if our suffix appears in the results
        response.split("\n").any? { |line| line.start_with?(suffix) }
      rescue => e
        Rails.logger.error("Password breach check failed: #{e.message}")
        false # Fail open (don't block user if service is down)
      end

      private

      def self.fetch_hashes(prefix)
        uri = URI("#{HIBP_API_URL}#{prefix}")
        response = Net::HTTP.get_response(uri)

        return response.body if response.is_a?(Net::HTTPSuccess)

        nil
      end
    end
  end
end
```

### 5. Controllers

Create `app/controllers/better_authy/passwords_controller.rb`:

```ruby
module BetterAuthy
  class PasswordsController < ApplicationController
    include BetterAuthy::Authentication

    before_action :require_no_authentication!, only: [:new, :create, :edit, :update]

    # GET /auth/passwords/new - Request password reset form
    def new
    end

    # POST /auth/passwords - Request password reset
    def create
      result = PasswordService.request_reset(
        email: params[:email],
        request: request
      )

      if result[:success]
        redirect_to sign_in_path,
          notice: t('better_authy.messages.password.reset_sent')
      else
        flash.now[:alert] = error_message(result[:error])
        render :new, status: :unprocessable_entity
      end
    end

    # GET /auth/passwords/edit?token=... - Reset password form
    def edit
      @token = params[:token]
    end

    # PATCH /auth/passwords/:token - Reset password
    def update
      result = PasswordService.reset_password(
        token: params[:token],
        password: params[:password],
        password_confirmation: params[:password_confirmation],
        request: request
      )

      if result[:success]
        sign_in(result[:user])
        redirect_to after_sign_in_path,
          notice: t('better_authy.messages.password.reset_success')
      else
        flash.now[:alert] = error_message(result[:error])
        @token = params[:token]
        render :edit, status: :unprocessable_entity
      end
    end

    private

    def error_message(error_key)
      t("better_authy.errors.password.#{error_key}")
    end
  end
end
```

Create `app/controllers/better_authy/sessions_controller.rb` (extend from Phase 05):

```ruby
module BetterAuthy
  class SessionsController < ApplicationController
    include BetterAuthy::Authentication

    before_action :require_no_authentication!, only: [:new, :create]
    before_action :require_authentication!, only: [:destroy]

    # GET /auth/sign_in
    def new
      # Show sign-in form (password + passwordless options)
    end

    # POST /auth/sign_in - Password authentication
    def create
      result = PasswordService.authenticate(
        email: params[:email],
        password: params[:password],
        request: request
      )

      if result[:success]
        sign_in(result[:user], remember: params[:remember_me])
        redirect_to after_sign_in_path,
          notice: t('better_authy.messages.signed_in')
      else
        flash.now[:alert] = error_message(result[:error])
        render :new, status: :unprocessable_entity
      end
    end

    # DELETE /auth/sign_out
    def destroy
      sign_out
      redirect_to after_sign_out_path,
        notice: t('better_authy.messages.signed_out')
    end

    private

    def error_message(error_key)
      t("better_authy.errors.sessions.#{error_key}")
    end
  end
end
```

### 6. Mailers

Create `app/mailers/better_authy/password_mailer.rb`:

```ruby
module BetterAuthy
  class PasswordMailer < ApplicationMailer
    def reset_password(user, token)
      @user = user
      @reset_url = edit_password_url(token: token)
      @expires_in = "4 hours"

      mail(
        to: @user.email,
        subject: t('better_authy.mailers.password.reset.subject')
      )
    end

    def password_changed(user)
      @user = user

      mail(
        to: @user.email,
        subject: t('better_authy.mailers.password.changed.subject')
      )
    end
  end
end
```

### 7. Routes

```ruby
BetterAuthy::Engine.routes.draw do
  namespace :auth do
    # Sessions (password authentication)
    get 'sign_in', to: 'sessions#new', as: :sign_in
    post 'sign_in', to: 'sessions#create'
    delete 'sign_out', to: 'sessions#destroy', as: :sign_out

    # Password reset
    resources :passwords, only: [:new, :create, :edit, :update], param: :token
  end
end
```

### 8. Configuration

```ruby
BetterAuthy.configure do |config|
  # Password settings
  config.password_enabled = false
  config.password_min_length = 8
  config.password_max_length = 128
  config.password_breach_detection_enabled = true
  config.password_reset_token_expiry = 4.hours
end
```

## Testing Checklist

### Unit Tests

- [ ] Test password generator creates migration
- [ ] Test password validation (length, complexity)
- [ ] Test password breach detection
- [ ] Test PasswordService.authenticate
- [ ] Test PasswordService.request_reset
- [ ] Test PasswordService.reset_password
- [ ] Test password reset token expiration

### Integration Tests

- [ ] Test password authentication flow
- [ ] Test password reset flow
- [ ] Test breached password rejection
- [ ] Test hybrid mode (password + passwordless)
- [ ] Test rate limiting for password auth

## Acceptance Criteria

- [ ] `rails g better_authy:add_password` creates migration
- [ ] Password authentication works
- [ ] Password reset flow works (email → token → reset)
- [ ] Password complexity validation enforced
- [ ] Breached passwords are rejected (HaveIBeenPwned)
- [ ] Password reset tokens expire after 4 hours
- [ ] Users notified when password changes
- [ ] Hybrid mode works (both password and passwordless available)
- [ ] All tests pass (100% coverage)

## Testing Commands

```bash
# Generate migration
rails g better_authy:add_password
rails db:migrate

# Test authentication
rails console
> user = User.create!(email: 'test@example.com', password: 'SecurePass123', password_confirmation: 'SecurePass123')
> result = BetterAuthy::Services::PasswordService.authenticate(email: 'test@example.com', password: 'SecurePass123')
> result[:success]  # => true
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
1. Proceed to [Phase 09: Device Recognition & Remember Me](./09_device_recognition.md)
2. Users can now choose between passwordless and password authentication
3. Password reset flow is available

## Notes

- **Hybrid mode**: Both password and passwordless can coexist
- **Breach detection**: Uses HaveIBeenPwned k-anonymity API (privacy-preserving)
- **Migration path**: Makes it easy to migrate from Devise
- **Optional**: password_digest column is only added if needed

## References

- features.md lines 1680-1736 (Password Authentication)
- features.md lines 6376-6401 (Phase 5: Password Authentication)
