# Phase 09: Device Recognition & Remember Me

**Priority**: MEDIUM
**Estimated Time**: 4-5 days
**Dependencies**: Phase 05 (Session Management)
**Rails Version**: 8.1+

## Overview

Implement device fingerprinting and "remember me" functionality to recognize returning users and provide seamless authentication on trusted devices.

## Goals

1. Implement multi-layer device fingerprinting
2. Create DeviceService for device management
3. Implement "remember me" token generation and verification
4. Add device management UI (list, revoke)
5. Automatic token rotation for security
6. Device-based security alerts

## Implementation Checklist

### 1. Device Fingerprinting

Create `lib/better_authy/services/device_service.rb`:

```ruby
module BetterAuthy
  module Services
    class DeviceService
      # Generate device fingerprint from request
      def self.generate_fingerprint(request)
        components = [
          request.user_agent,
          request.remote_ip,
          request.headers['Accept-Language'],
          request.headers['Sec-CH-UA'], # Client hints
          request.headers['Sec-CH-UA-Platform']
        ].compact

        fingerprint_string = components.join('|')
        Digest::SHA256.hexdigest(fingerprint_string)
      end

      # Find or create device fingerprint for user
      def self.recognize_device(user:, request:)
        fingerprint_hash = generate_fingerprint(request)

        device = user.device_fingerprints.find_by(fingerprint_hash: fingerprint_hash)

        if device
          device.update(last_used_at: Time.current)
          { recognized: true, device: device }
        else
          { recognized: false, fingerprint_hash: fingerprint_hash }
        end
      end

      # Remember device (create remember token)
      def self.remember_device(user:, request:)
        fingerprint_hash = generate_fingerprint(request)

        # Generate remember token
        token = BetterAuthy::TokenHasher.generate_token(format: :hex, length: 32)
        token_digest = BetterAuthy::TokenHasher.hash_token(token)

        device = user.device_fingerprints.find_or_initialize_by(
          fingerprint_hash: fingerprint_hash
        )

        device.update!(
          remember_token_digest: token_digest,
          remember_expires_at: 2.weeks.from_now,
          last_used_at: Time.current,
          request_user_agent: request.user_agent,
          request_ip: request.remote_ip
        )

        { device: device, token: token }
      end

      # Verify remember token
      def self.verify_remember_token(token)
        token_digest = BetterAuthy::TokenHasher.hash_token(token)

        device = device_fingerprint_class
          .includes(:user)
          .find_by(remember_token_digest: token_digest)

        return { success: false, error: :invalid_token } unless device
        return { success: false, error: :expired } if device.remember_expires_at < Time.current

        # Update last used
        device.update(last_used_at: Time.current)

        # Rotate token for security (every 3 days)
        if device.remember_expires_at < 11.days.from_now
          new_token = rotate_remember_token(device)
          { success: true, user: device.user, device: device, new_token: new_token }
        else
          { success: true, user: device.user, device: device }
        end
      end

      # Forget device (remove remember token)
      def self.forget_device(device)
        device.update(
          remember_token_digest: nil,
          remember_expires_at: nil
        )
      end

      # Revoke device completely
      def self.revoke_device(device)
        device.destroy
      end

      # Cleanup stale devices (not used in 90 days)
      def self.cleanup_stale_devices
        device_fingerprint_class
          .where('last_used_at < ?', 90.days.ago)
          .delete_all
      end

      private

      def self.rotate_remember_token(device)
        token = BetterAuthy::TokenHasher.generate_token(format: :hex, length: 32)
        token_digest = BetterAuthy::TokenHasher.hash_token(token)

        device.update!(
          remember_token_digest: token_digest,
          remember_expires_at: 2.weeks.from_now
        )

        token
      end

      def self.device_fingerprint_class
        BetterAuthy.configuration.device_fingerprint_class_name.constantize
      end
    end
  end
end
```

### 2. Update Authentication Concern

Extend `lib/better_authy/authentication.rb` from Phase 05:

```ruby
def sign_in(user, remember: false)
  reset_session

  session[:user_id] = user.id
  session[:authenticated_at] = Time.current.to_i

  # Remember device if requested
  if remember && BetterAuthy.configuration.device_recognition_enabled
    result = remember_device_for(user)
    cookies.signed.permanent[:remember_token] = result[:token]
  end

  # Update user activity
  user.update!(
    last_sign_in_at: Time.current,
    last_sign_in_ip: request.remote_ip,
    sign_in_count: user.sign_in_count + 1
  )

  user
end

def current_user
  return @current_user if defined?(@current_user)

  @current_user = if session[:user_id]
    user_class.find_by(id: session[:user_id])
  elsif remember_token = cookies.signed[:remember_token]
    authenticate_from_remember_token(remember_token)
  end

  if @current_user && (@current_user.suspended? || @current_user.locked?)
    sign_out
    @current_user = nil
  end

  @current_user
end

def current_device
  return nil unless current_user && request
  @current_device ||= DeviceService.recognize_device(
    user: current_user,
    request: request
  )[:device]
end

def recognized_device?
  current_device.present?
end

private

def remember_device_for(user)
  DeviceService.remember_device(user: user, request: request)
end

def forget_device
  return unless cookies.signed[:remember_token]

  token_digest = BetterAuthy::TokenHasher.hash_token(cookies.signed[:remember_token])
  device = DeviceFingerprint.find_by(remember_token_digest: token_digest)

  DeviceService.forget_device(device) if device

  cookies.delete(:remember_token)
end

def authenticate_from_remember_token(token)
  result = DeviceService.verify_remember_token(token)

  if result[:success]
    # Rotate token if needed
    if result[:new_token]
      cookies.signed.permanent[:remember_token] = result[:new_token]
    end

    result[:user]
  else
    cookies.delete(:remember_token)
    nil
  end
end
```

### 3. DevicesController (Management UI)

Create `app/controllers/better_authy/devices_controller.rb`:

```ruby
module BetterAuthy
  class DevicesController < ApplicationController
    include BetterAuthy::Authentication

    before_action :require_authentication!

    # GET /auth/devices
    def index
      @devices = current_user.device_fingerprints.order(last_used_at: :desc)
      @current_device = current_device
    end

    # DELETE /auth/devices/:id
    def destroy
      device = current_user.device_fingerprints.find(params[:id])

      if device == current_device
        flash[:alert] = t('better_authy.devices.cannot_revoke_current')
      else
        DeviceService.revoke_device(device)
        flash[:notice] = t('better_authy.devices.revoked')
      end

      redirect_to devices_path
    end

    # DELETE /auth/devices
    def destroy_all
      current_user.device_fingerprints.where.not(id: current_device&.id).destroy_all
      flash[:notice] = t('better_authy.devices.all_revoked')
      redirect_to devices_path
    end
  end
end
```

### 4. Cleanup Job

Create `app/jobs/better_authy/cleanup_stale_devices_job.rb`:

```ruby
module BetterAuthy
  class CleanupStaleDevicesJob < ApplicationJob
    queue_as :default

    def perform
      count = DeviceService.cleanup_stale_devices
      Rails.logger.info("Cleaned up #{count} stale devices")
    end
  end
end
```

Schedule to run daily.

### 5. Configuration

```ruby
BetterAuthy.configure do |config|
  # Device recognition
  config.device_recognition_enabled = true
  config.remember_me_duration = 2.weeks
  config.stale_device_cleanup_period = 90.days
end
```

## Testing Checklist

- [ ] Test device fingerprint generation
- [ ] Test device recognition (returning user)
- [ ] Test remember token generation and verification
- [ ] Test remember token rotation
- [ ] Test device management UI
- [ ] Test stale device cleanup

## Acceptance Criteria

- [ ] Devices are fingerprinted accurately
- [ ] Remember me checkbox works
- [ ] Remember tokens auto-rotate every 3 days
- [ ] Users can view and revoke devices
- [ ] Stale devices are cleaned up automatically
- [ ] All tests pass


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
1. Proceed to [Phase 10: Rate Limiting](./10_rate_limiting.md)

## References

- features.md lines 1769-1795 (Device Recognition)
- features.md lines 6402-6426 (Phase 6: Device Recognition)
