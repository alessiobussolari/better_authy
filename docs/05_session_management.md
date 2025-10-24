# Phase 05: Session Management & Security

**Priority**: CRITICAL - Security Essential
**Estimated Time**: 3-4 days
**Dependencies**: Phase 04 (Passwordless Email)
**Rails Version**: 8.1+

## Overview

Implement secure session management with session fixation protection, authentication helpers, and proper sign-in/sign-out flows. This phase is SECURITY-CRITICAL.

## Goals

1. Implement session fixation protection (reset_session after auth)
2. Create Authentication concern for controllers
3. Implement sign_in and sign_out helpers
4. Create current_user helper
5. Implement authentication filters (require_authentication!)
6. Track user activity (last_sign_in_at, sign_in_count)
7. Handle "remember me" integration points (Phase 09)

## Security Requirements

### Session Fixation Protection

**CRITICAL**: Must call `reset_session` immediately after successful authentication to prevent session fixation attacks.

```ruby
# CORRECT:
def sign_in(user)
  reset_session  # ← MUST be first
  session[:user_id] = user.id
  session[:authenticated_at] = Time.current.to_i
  # ... rest of sign-in logic
end

# INCORRECT (vulnerable to session fixation):
def sign_in(user)
  session[:user_id] = user.id  # ← Session ID not regenerated
end
```

## Implementation Checklist

### 1. Authentication Concern

Create `lib/better_authy/authentication.rb`:

#### 1.1 Core Session Methods

- [ ] Implement `sign_in(user, remember: false)`
  - [ ] **MUST call reset_session FIRST** (session fixation protection)
  - [ ] Set session[:user_id]
  - [ ] Set session[:authenticated_at]
  - [ ] Update user activity (last_sign_in_at, last_sign_in_ip, sign_in_count)
  - [ ] Handle remember_me if requested (Phase 09 integration point)
  - [ ] Publish 'user.signed_in' event (for audit logging Phase 12)

```ruby
module BetterAuthy
  module Authentication
    extend ActiveSupport::Concern

    included do
      helper_method :current_user, :user_signed_in?, :current_device
    end

    # Sign in user
    # @param user [ApplicationRecord] The user to sign in
    # @param remember [Boolean] Whether to set remember_me cookie (Phase 09)
    def sign_in(user, remember: false)
      # CRITICAL: Reset session to prevent fixation attack
      reset_session

      # Set session data
      session[:user_id] = user.id
      session[:authenticated_at] = Time.current.to_i

      # Update user activity
      user.update!(
        last_sign_in_at: Time.current,
        last_sign_in_ip: request.remote_ip,
        sign_in_count: user.sign_in_count + 1
      )

      # Remember me (implemented in Phase 09)
      if remember && BetterAuthy.configuration.device_recognition_enabled
        remember_device_for(user)
      end

      # Publish event for audit logging (Phase 12)
      BetterAuthy::Events.publish('user.signed_in', {
        user: user,
        ip: request.remote_ip,
        user_agent: request.user_agent,
        timestamp: Time.current
      })

      user
    end

    # Sign out current user
    def sign_out
      user = current_user

      # Forget device (implemented in Phase 09)
      forget_device if BetterAuthy.configuration.device_recognition_enabled

      # Clear session
      reset_session

      # Publish event for audit logging (Phase 12)
      if user
        BetterAuthy::Events.publish('user.signed_out', {
          user: user,
          ip: request.remote_ip,
          timestamp: Time.current
        })
      end

      true
    end

    # Get current signed-in user
    # @return [User, nil] Current user or nil
    def current_user
      return @current_user if defined?(@current_user)

      @current_user = if session[:user_id]
        user_class.find_by(id: session[:user_id])
      elsif remember_token = cookies.signed[:remember_token]
        # Remember me authentication (Phase 09)
        authenticate_from_remember_token(remember_token)
      end

      # Check if user is suspended/locked
      if @current_user && (@current_user.suspended? || @current_user.locked?)
        sign_out
        @current_user = nil
      end

      @current_user
    end

    # Check if user is signed in
    # @return [Boolean]
    def user_signed_in?
      current_user.present?
    end

    # Require authentication
    # Redirect to sign-in page if not authenticated
    def require_authentication!
      unless user_signed_in?
        store_location_for_return
        redirect_to sign_in_path, alert: t('better_authy.errors.authentication_required')
      end
    end

    # Require NO authentication (for sign-in, registration pages)
    def require_no_authentication!
      if user_signed_in?
        redirect_to after_sign_in_path, notice: t('better_authy.messages.already_signed_in')
      end
    end

    private

    def user_class
      BetterAuthy.configuration.user_class_name.constantize
    end

    def sign_in_path
      BetterAuthy::Engine.routes.url_helpers.auth_sign_in_path
    end

    def after_sign_in_path
      stored_location || main_app.root_path
    end

    def store_location_for_return
      session[:return_to] = request.fullpath if request.get? && !request.xhr?
    end

    def stored_location
      session.delete(:return_to)
    end

    # Placeholder for Phase 09
    def remember_device_for(user)
      # Will be implemented in Phase 09
    end

    def forget_device
      # Will be implemented in Phase 09
    end

    def authenticate_from_remember_token(token)
      # Will be implemented in Phase 09
      nil
    end

    def current_device
      # Will be implemented in Phase 09
      nil
    end
  end
end
```

#### 1.2 Dynamic Helper Names

- [ ] Support custom model names
  - [ ] If user_class_name is "Admin", provide `current_admin` and `admin_signed_in?`
  - [ ] If user_class_name is "User", provide `current_user` and `user_signed_in?`

```ruby
# In Authentication concern:
included do
  # Dynamic helper method names based on configuration
  model_name = BetterAuthy.configuration.user_class_name.underscore

  # Define current_user / current_admin / etc.
  define_method("current_#{model_name}") do
    current_user
  end

  # Define user_signed_in? / admin_signed_in? / etc.
  define_method("#{model_name}_signed_in?") do
    user_signed_in?
  end

  # Define require_admin! / require_user! / etc.
  define_method("require_#{model_name}!") do
    require_authentication!
  end

  helper_method "current_#{model_name}", "#{model_name}_signed_in?"
end
```

### 2. Session Timeout

- [ ] Implement session timeout (configurable, default: 30 days)
- [ ] Check session age on each request
- [ ] Expire stale sessions

```ruby
# In Authentication concern:
def check_session_timeout
  if session[:authenticated_at]
    authenticated_at = Time.at(session[:authenticated_at])
    timeout = BetterAuthy.configuration.session_timeout || 30.days

    if authenticated_at < timeout.ago
      sign_out
      redirect_to sign_in_path, alert: t('better_authy.errors.session_expired')
    end
  end
end

# In ApplicationController:
before_action :check_session_timeout, if: :user_signed_in?
```

### 3. Integration with Controllers

Update `app/controllers/better_authy/passwordless_controller.rb`:

```ruby
module BetterAuthy
  class PasswordlessController < ApplicationController
    include BetterAuthy::Authentication

    before_action :require_no_authentication!, only: [:request_challenge, :verify]

    def request_challenge
      result = PasswordlessService.request_challenge(
        email: params[:email],
        delivery_method: params[:delivery_method] || 'email',
        request: request
      )

      if result[:success]
        render json: {
          success: true,
          message: t('better_authy.messages.passwordless.challenge_sent')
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
        sign_in(result[:user])  # ← Uses Authentication concern
        redirect_to after_sign_in_path, notice: t('better_authy.messages.signed_in')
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

### 4. Sessions Controller (Sign Out)

Create `app/controllers/better_authy/sessions_controller.rb`:

```ruby
module BetterAuthy
  class SessionsController < ApplicationController
    include BetterAuthy::Authentication

    before_action :require_authentication!, only: [:destroy]

    # DELETE /auth/sessions
    def destroy
      sign_out
      redirect_to after_sign_out_path, notice: t('better_authy.messages.signed_out')
    end

    private

    def after_sign_out_path
      main_app.root_path
    end
  end
end
```

- [ ] Add route: `delete '/auth/sessions', to: 'sessions#destroy', as: :sign_out`

### 5. ApplicationController Integration

Update host app's `ApplicationController`:

```ruby
# app/controllers/application_controller.rb
class ApplicationController < ActionController::Base
  include BetterAuthy::Authentication

  # Optional: Enable session timeout check
  before_action :check_session_timeout, if: :user_signed_in?
end
```

### 6. Configuration Options

Add to initializer:

```ruby
BetterAuthy.configure do |config|
  # Session settings
  config.session_timeout = 30.days
  config.remember_me_duration = 2.weeks  # Phase 09

  # Paths (customize in host app)
  config.after_sign_in_path = ->(controller) { controller.main_app.root_path }
  config.after_sign_out_path = ->(controller) { controller.main_app.root_path }
  config.sign_in_path = ->(controller) { controller.main_app.sign_in_path }
end
```

### 7. Secure Cookie Configuration

- [ ] Ensure secure cookie settings in Rails config

```ruby
# config/initializers/session_store.rb (generated by host app)
Rails.application.config.session_store :cookie_store,
  key: '_better_authy_session',
  secure: Rails.env.production?,  # HTTPS only in production
  httponly: true,                  # Not accessible via JavaScript
  same_site: :lax                  # CSRF protection
```

### 8. CSRF Protection

- [ ] Ensure Rails CSRF protection is enabled
- [ ] Include CSRF token in all forms
- [ ] Handle CSRF token in AJAX requests

```ruby
# In ApplicationController (or BetterAuthy base controller)
protect_from_forgery with: :exception
```

## Testing Checklist

### Unit Tests

- [ ] Test sign_in method
  - [ ] Calls reset_session (session fixation protection)
  - [ ] Sets session[:user_id]
  - [ ] Sets session[:authenticated_at]
  - [ ] Updates user activity (last_sign_in_at, etc.)
  - [ ] Increments sign_in_count
  - [ ] Publishes 'user.signed_in' event

- [ ] Test sign_out method
  - [ ] Calls reset_session
  - [ ] Clears current_user
  - [ ] Publishes 'user.signed_out' event

- [ ] Test current_user
  - [ ] Returns user if session[:user_id] is set
  - [ ] Returns nil if session is empty
  - [ ] Returns nil if user is suspended
  - [ ] Returns nil if user is locked
  - [ ] Signs out suspended/locked users

- [ ] Test require_authentication!
  - [ ] Redirects to sign-in if not authenticated
  - [ ] Stores return URL for redirect after sign-in
  - [ ] Allows request if authenticated

- [ ] Test session timeout
  - [ ] Allows request if session is fresh
  - [ ] Signs out and redirects if session is stale

### Integration Tests

- [ ] Test full sign-in flow
  - [ ] User requests magic link
  - [ ] User clicks magic link
  - [ ] User is signed in (session created)
  - [ ] Session ID changes (fixation protection)
  - [ ] User activity is tracked

- [ ] Test sign-out flow
  - [ ] User clicks sign-out
  - [ ] Session is cleared
  - [ ] User is redirected
  - [ ] current_user returns nil

- [ ] Test protected resources
  - [ ] Anonymous user cannot access protected page
  - [ ] Signed-in user can access protected page
  - [ ] Return URL works after sign-in

- [ ] Test session fixation protection
  - [ ] Session ID before sign-in != Session ID after sign-in
  - [ ] Old session ID is invalidated

### Security Tests

- [ ] Test session fixation attack prevention
  - [ ] Attacker cannot use victim's pre-auth session ID
  - [ ] Session ID regenerated on sign-in

- [ ] Test session timeout
  - [ ] Old session cannot be reused after timeout

- [ ] Test suspended/locked users
  - [ ] Suspended user is signed out automatically
  - [ ] Locked user is signed out automatically

## Acceptance Criteria

- [ ] sign_in method regenerates session ID (fixation protection)
- [ ] sign_in updates user activity tracking
- [ ] sign_out clears session completely
- [ ] current_user returns correct user
- [ ] require_authentication! protects routes
- [ ] Session timeout works correctly
- [ ] Suspended/locked users are automatically signed out
- [ ] Dynamic helper names work (current_admin, admin_signed_in?, etc.)
- [ ] All tests pass (100% coverage)
- [ ] Security tests verify fixation protection

## Testing Commands

```bash
# Unit tests
bundle exec rake test TEST=test/lib/better_authy/authentication_test.rb

# Integration tests
bundle exec rake test TEST=test/integration/session_management_test.rb

# Security tests
bundle exec rake test TEST=test/security/session_fixation_test.rb

# Manual testing
rails console
> user = User.create!(email: 'test@example.com')
> app.sign_in(user)
> app.session[:user_id]  # => user.id
> app.current_user  # => user
> app.user_signed_in?  # => true
> app.sign_out
> app.current_user  # => nil
> app.user_signed_in?  # => false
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
1. Proceed to [Phase 06: Token Hashing & Encryption](./06_token_hashing.md)
2. Implement proper token hashing for all token types
3. Add encryption for sensitive data

## Notes

- Session fixation protection is NON-NEGOTIABLE - must be implemented
- Test session ID regeneration thoroughly
- Consider adding Rack::Attack for additional rate limiting at rack level
- Document session timeout behavior in user-facing docs
- Consider adding "Secure" flag to cookies in production only (allow localhost in dev)

## References

- features.md lines 5076-5093 (Session Fixation Protection)
- features.md lines 5057-5073 (Secure Defaults)
- features.md lines 6310-6354 (Phase 2: Passwordless Email + Session Management)
