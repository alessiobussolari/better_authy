# Phase 11: TOTP/HOTP Multi-Factor Authentication

**Priority**: HIGH - Security Feature
**Estimated Time**: 4-5 days
**Dependencies**: Phase 03 (OTP tables), Phase 06 (Encryption)
**Rails Version**: 8.1+

## Overview

Implement Time-based One-Time Password (TOTP) and HMAC-based One-Time Password (HOTP) for two-factor authentication, with QR code generation and recovery codes.

## Goals

1. Implement OTP setup wizard with QR code
2. Add TOTP/HOTP verification
3. Generate and manage recovery codes
4. Encrypt OTP secrets
5. Support authenticator apps (Google Authenticator, Authy, etc.)

## Implementation Checklist

### 1. Add ROTP Gem

```ruby
# Gemfile
gem 'rotp'
gem 'rqrcode'
```

### 2. OTP Service

```ruby
module BetterAuthy
  module Services
    class OtpService
      # Enable OTP for user (setup wizard)
      def self.enable(user:, otp_type: 'totp')
        # Generate secret
        secret = ROTP::Base32.random

        # Create OTP setting
        otp_setting = user.build_otp_setting(
          secret: secret,  # Will be encrypted by model
          otp_type: otp_type,
          counter: 0
        )

        otp_setting.save!

        # Generate recovery codes
        recovery_codes = generate_recovery_codes(user, count: 10)

        {
          success: true,
          otp_setting: otp_setting,
          secret: secret,
          recovery_codes: recovery_codes,
          provisioning_uri: provisioning_uri(user, secret)
        }
      end

      # Verify OTP code
      def self.verify(user:, code:)
        otp_setting = user.otp_setting

        return { success: false, error: :not_enabled } unless otp_setting

        # Try TOTP/HOTP verification
        if otp_setting.otp_type == 'totp'
          verified = verify_totp(otp_setting, code)
        else
          verified = verify_hotp(otp_setting, code)
        end

        if verified
          otp_setting.update!(
            last_used_at: Time.current,
            enabled_at: Time.current if otp_setting.enabled_at.nil?
          )
          { success: true }
        else
          # Try recovery code
          if verify_recovery_code(user, code)
            { success: true, recovery_code_used: true }
          else
            { success: false, error: :invalid_code }
          end
        end
      end

      # Generate QR code
      def self.generate_qr_code(provisioning_uri)
        qr = RQRCode::QRCode.new(provisioning_uri)
        qr.as_svg(
          offset: 0,
          color: '000',
          shape_rendering: 'crispEdges',
          module_size: 4
        )
      end

      private

      def self.verify_totp(otp_setting, code)
        totp = ROTP::TOTP.new(otp_setting.secret, issuer: issuer)
        totp.verify(code, drift_behind: 30, drift_ahead: 30)
      end

      def self.verify_hotp(otp_setting, code)
        hotp = ROTP::HOTP.new(otp_setting.secret)
        verified = hotp.verify(code, otp_setting.counter)

        if verified
          otp_setting.increment!(:counter)
        end

        verified
      end

      def self.verify_recovery_code(user, code)
        user.otp_recovery_codes.where(used_at: nil).find_each do |recovery_code|
          if BetterAuthy::PasswordHasher.verify_secret(code, recovery_code.code_digest)
            recovery_code.update!(used_at: Time.current)
            user.otp_setting.decrement!(:backup_codes_count)
            return true
          end
        end

        false
      end

      def self.generate_recovery_codes(user, count: 10)
        codes = []

        count.times do
          raw_code = BetterAuthy::PasswordHasher.generate_recovery_code
          code_digest = BetterAuthy::PasswordHasher.hash_secret(raw_code)

          user.otp_recovery_codes.create!(code_digest: code_digest)
          codes << raw_code
        end

        user.otp_setting.update!(backup_codes_count: count)
        codes
      end

      def self.provisioning_uri(user, secret)
        totp = ROTP::TOTP.new(secret, issuer: issuer)
        totp.provisioning_uri(user.email)
      end

      def self.issuer
        Rails.application.class.module_parent_name
      end
    end
  end
end
```

### 3. OTP Controller

```ruby
module BetterAuthy
  class OtpController < ApplicationController
    include BetterAuthy::Authentication

    before_action :require_authentication!

    # GET /auth/otp/setup
    def new
      return redirect_to otp_path if current_user.otp_enabled?

      result = OtpService.enable(user: current_user)

      @secret = result[:secret]
      @provisioning_uri = result[:provisioning_uri]
      @qr_code = OtpService.generate_qr_code(@provisioning_uri)
      @recovery_codes = result[:recovery_codes]
    end

    # POST /auth/otp/verify_setup
    def create
      result = OtpService.verify(user: current_user, code: params[:code])

      if result[:success]
        current_user.otp_setting.update!(enabled_at: Time.current)
        redirect_to root_path, notice: t('better_authy.otp.enabled')
      else
        flash.now[:alert] = t('better_authy.otp.invalid_code')
        render :new
      end
    end

    # DELETE /auth/otp
    def destroy
      current_user.otp_setting&.destroy
      current_user.otp_recovery_codes.destroy_all
      redirect_to root_path, notice: t('better_authy.otp.disabled')
    end
  end
end
```

## Testing

- [ ] Test OTP secret generation and encryption
- [ ] Test TOTP verification (with drift)
- [ ] Test HOTP verification
- [ ] Test recovery code generation and usage
- [ ] Test QR code generation

## Acceptance Criteria

- [ ] Users can enable 2FA with QR code
- [ ] TOTP codes verify correctly
- [ ] Recovery codes work as backup
- [ ] OTP secrets are encrypted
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

## References

- features.md lines 1738-1766 (TOTP/HOTP)
