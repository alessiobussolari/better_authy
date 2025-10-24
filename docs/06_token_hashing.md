# Phase 06: Token Hashing & Encryption

**Priority**: HIGH - Security Essential
**Estimated Time**: 2-3 days
**Dependencies**: Phase 04, 05 (Core Authentication)
**Rails Version**: 8.1+

## Overview

Implement secure token hashing and encryption for all sensitive data. This includes passwordless tokens, remember-me tokens, OTP secrets, and other sensitive fields.

## Goals

1. Implement HMAC-SHA256 hashing for lookup tokens
2. Implement bcrypt hashing for password-like secrets
3. Use Rails 7+ encryption for sensitive data
4. Implement key rotation procedures
5. Document security practices

## Token Types & Hashing Strategies

### 1. Lookup Tokens (HMAC-SHA256)

**Used for**: Passwordless tokens, remember-me tokens, session tokens
**Strategy**: HMAC-SHA256 with pepper for fast lookup

**Why HMAC-SHA256?**
- Fast verification (database lookup)
- Secure against rainbow tables (keyed hash)
- Supports efficient database indexing

#### 1.1 Implementation

Create `lib/better_authy/token_hasher.rb`:

```ruby
module BetterAuthy
  module TokenHasher
    # Hash token for database storage and lookup
    # @param token [String] Raw token
    # @return [String] Hex-encoded HMAC-SHA256 hash
    def self.hash_token(token)
      OpenSSL::HMAC.hexdigest('SHA256', pepper, token)
    end

    # Verify token matches hash
    # @param token [String] Raw token
    # @param token_digest [String] Stored hash
    # @return [Boolean]
    def self.verify_token(token, token_digest)
      Rack::Utils.secure_compare(hash_token(token), token_digest)
    end

    # Generate secure random token
    # @param format [Symbol] :uuid or :hex or :alphanumeric
    # @param length [Integer] Length for hex/alphanumeric
    # @return [String]
    def self.generate_token(format: :uuid, length: 32)
      case format
      when :uuid
        SecureRandom.uuid
      when :hex
        SecureRandom.hex(length)
      when :alphanumeric
        SecureRandom.alphanumeric(length)
      end
    end

    # Get pepper from credentials or secret_key_base
    # @return [String]
    def self.pepper
      @pepper ||= Rails.application.credentials.dig(:better_authy, :token_pepper) ||
                  Rails.application.secret_key_base
    end
  end
end
```

- [ ] Create TokenHasher module
- [ ] Implement hash_token method (HMAC-SHA256)
- [ ] Implement verify_token method (constant-time comparison)
- [ ] Implement generate_token method (multiple formats)
- [ ] Use pepper from credentials (with fallback)

#### 1.2 Usage in PasswordlessService

Update Phase 04 implementation:

```ruby
# In PasswordlessService:
def self.request_challenge(email:, delivery_method:, request:)
  # ...

  # Generate token
  raw_token = BetterAuthy::TokenHasher.generate_token(format: :uuid)
  token_digest = BetterAuthy::TokenHasher.hash_token(raw_token)

  # Create challenge
  challenge = user.passwordless_challenges.create!(
    token_digest: token_digest,
    delivery_method: delivery_method,
    expires_at: 15.minutes.from_now,
    # ...
  )

  # Send raw token to user (never store raw token)
  deliver_challenge(user, raw_token, delivery_method)

  { success: true, user: user, challenge: challenge }
end

def self.verify_challenge(token:, request:)
  # Hash incoming token for lookup
  token_digest = BetterAuthy::TokenHasher.hash_token(token)

  challenge = passwordless_challenge_class
    .find_by(token_digest: token_digest)

  # Constant-time comparison (already handled by hash lookup)
  # ...
end
```

### 2. Password-like Secrets (bcrypt)

**Used for**: OTP recovery codes, password_digest (Phase 08)
**Strategy**: bcrypt with cost factor 12

**Why bcrypt?**
- Computationally expensive (slow brute-force)
- Adaptive cost factor (future-proof)
- Industry standard for passwords

#### 2.1 Implementation

Create `lib/better_authy/password_hasher.rb`:

```ruby
module BetterAuthy
  module PasswordHasher
    # Hash password or recovery code
    # @param secret [String] Raw secret
    # @return [String] bcrypt hash
    def self.hash_secret(secret)
      BCrypt::Password.create(secret, cost: cost_factor)
    end

    # Verify secret matches hash
    # @param secret [String] Raw secret
    # @param secret_digest [String] Stored bcrypt hash
    # @return [Boolean]
    def self.verify_secret(secret, secret_digest)
      BCrypt::Password.new(secret_digest) == secret
    rescue BCrypt::Errors::InvalidHash
      false
    end

    # Cost factor (default: 12)
    # @return [Integer]
    def self.cost_factor
      Rails.env.test? ? 4 : 12  # Lower cost in tests for speed
    end

    # Generate recovery code (8 alphanumeric characters)
    # @return [String]
    def self.generate_recovery_code
      SecureRandom.alphanumeric(8).upcase
    end
  end
end
```

- [ ] Create PasswordHasher module
- [ ] Implement hash_secret method (bcrypt, cost: 12)
- [ ] Implement verify_secret method (constant-time)
- [ ] Use lower cost in test environment (speed)
- [ ] Implement recovery code generation

#### 2.2 Usage in OTP Recovery Codes

```ruby
# In OtpService (Phase 11):
def self.generate_recovery_codes(user, count: 10)
  codes = []

  count.times do
    raw_code = BetterAuthy::PasswordHasher.generate_recovery_code
    code_digest = BetterAuthy::PasswordHasher.hash_secret(raw_code)

    user.otp_recovery_codes.create!(code_digest: code_digest)
    codes << raw_code  # Return raw codes to user (show once)
  end

  codes
end

def self.verify_recovery_code(user, code)
  user.otp_recovery_codes.where(used_at: nil).find_each do |recovery_code|
    if BetterAuthy::PasswordHasher.verify_secret(code, recovery_code.code_digest)
      recovery_code.update!(used_at: Time.current)
      return true
    end
  end

  false
end
```

### 3. Encrypted Fields (Rails 8.1 Encryption)

**Used for**: OTP secrets, OAuth tokens
**Strategy**: Rails 8 ActiveRecord encryption (AES-GCM)

**Why Rails 8.1 Encryption?**
- Deterministic encryption for lookups (optional)
- Automatic key rotation support
- Transparent to application code

#### 3.1 Setup

Generate encryption keys:

```bash
# Generate master key
rails credentials:edit

# Add to credentials.yml.enc:
better_authy:
  encryption:
    primary_key: <%= SecureRandom.hex(32) %>
    deterministic_key: <%= SecureRandom.hex(32) %>
    key_derivation_salt: <%= SecureRandom.hex(32) %>
```

#### 3.2 Usage in Models

```ruby
# In OtpSetting model (Phase 11):
class OtpSetting < ApplicationRecord
  belongs_to :user

  # Encrypt OTP secret
  encrypts :secret,
           deterministic: false,  # Non-deterministic (more secure)
           downcase: false         # Preserve case

  validates :otp_type, inclusion: { in: %w[totp hotp] }

  # Generate TOTP URI for QR code
  def provisioning_uri(issuer:)
    ROTP::TOTP.new(secret, issuer: issuer).provisioning_uri(user.email)
  end
end
```

```ruby
# In OAuthIdentity model (Phase 13):
class OAuthIdentity < ApplicationRecord
  belongs_to :user

  # Encrypt tokens
  encrypts :access_token, :refresh_token,
           deterministic: false,
           downcase: false

  validates :provider, inclusion: { in: %w[google github apple microsoft] }
end
```

- [ ] Add encryption to OtpSetting model (secret field)
- [ ] Add encryption to OAuthIdentity model (access_token, refresh_token)
- [ ] Use non-deterministic encryption (more secure)

### 4. Key Management

#### 4.1 Key Storage

- [ ] Store keys in Rails credentials (encrypted)
- [ ] Generate unique pepper for token hashing
- [ ] Generate encryption keys for ActiveRecord encryption

```yaml
# config/credentials.yml.enc
better_authy:
  token_pepper: "<%= SecureRandom.hex(64) %>"
  encryption:
    primary_key: "<%= SecureRandom.hex(32) %>"
    deterministic_key: "<%= SecureRandom.hex(32) %>"
    key_derivation_salt: "<%= SecureRandom.hex(32) %>"
```

#### 4.2 Key Rotation

Document key rotation procedure:

```ruby
# To rotate token pepper:
# 1. Add new pepper to credentials under :token_pepper_new
# 2. Update TokenHasher to try both peppers during verification
# 3. Schedule job to rehash all tokens with new pepper
# 4. After completion, remove old pepper

# To rotate encryption keys:
# 1. Use Rails built-in key rotation
# config/application.rb:
config.active_record.encryption.previous = [
  {
    key_provider: ActiveRecord::Encryption::DerivedSecretKeyProvider.new(old_secret),
    key_derivation_salt: old_salt
  }
]
# 2. Run rails db:encryption:rotate
```

- [ ] Document token pepper rotation procedure
- [ ] Document encryption key rotation (Rails built-in)
- [ ] Add rake task for token rehashing (if needed)

### 5. Constant-Time Comparison

Ensure all token/secret comparisons use constant-time algorithms:

```ruby
# CORRECT (constant-time):
Rack::Utils.secure_compare(hash_token(token), token_digest)

# INCORRECT (timing attack vulnerable):
hash_token(token) == token_digest
```

- [ ] Use `Rack::Utils.secure_compare` for all token comparisons
- [ ] Use BCrypt's built-in constant-time comparison
- [ ] Audit all comparison code for timing vulnerabilities

### 6. Security Best Practices

#### 6.1 Never Store Raw Tokens

- [ ] Always hash tokens before database storage
- [ ] Return raw token to user only once (during generation)
- [ ] Log hashed tokens only (never raw)

#### 6.2 Use Secure Random Generation

- [ ] Use SecureRandom for all token generation
- [ ] Never use `rand()` or `srand()` for security tokens
- [ ] Use sufficient entropy (at least 128 bits)

#### 6.3 Timing Attack Prevention

- [ ] All token comparisons must be constant-time
- [ ] Don't reveal existence of users via timing
- [ ] Don't reveal which field failed via timing

## Testing Checklist

### Unit Tests

- [ ] Test TokenHasher.hash_token
  - [ ] Returns hex string (64 chars for SHA256)
  - [ ] Same token hashes to same digest
  - [ ] Different tokens hash to different digests
  - [ ] Uses pepper from credentials

- [ ] Test TokenHasher.verify_token
  - [ ] Returns true for matching token
  - [ ] Returns false for non-matching token
  - [ ] Uses constant-time comparison

- [ ] Test TokenHasher.generate_token
  - [ ] UUID format generates valid UUID
  - [ ] Hex format generates correct length
  - [ ] Alphanumeric format generates correct length
  - [ ] Each call generates unique token

- [ ] Test PasswordHasher.hash_secret
  - [ ] Returns bcrypt hash
  - [ ] Cost factor is 12 (production)
  - [ ] Cost factor is 4 (test)

- [ ] Test PasswordHasher.verify_secret
  - [ ] Returns true for matching secret
  - [ ] Returns false for non-matching secret
  - [ ] Returns false for invalid hash

- [ ] Test ActiveRecord encryption
  - [ ] Encrypted fields are encrypted in database
  - [ ] Encrypted fields are decrypted when read
  - [ ] Can save and retrieve encrypted data

### Security Tests

- [ ] Test timing attacks
  - [ ] Token verification timing is constant
  - [ ] Secret verification timing is constant

- [ ] Test key rotation
  - [ ] Can verify tokens with old pepper during rotation
  - [ ] Can decrypt with old key during rotation

## Acceptance Criteria

- [ ] All tokens are hashed with HMAC-SHA256 before storage
- [ ] All recovery codes are hashed with bcrypt (cost: 12)
- [ ] All sensitive fields use Rails encryption
- [ ] All comparisons use constant-time algorithms
- [ ] Keys are stored in Rails credentials
- [ ] Key rotation procedure is documented
- [ ] All tests pass (100% coverage)
- [ ] Security audit confirms no timing vulnerabilities

## Testing Commands

```bash
# Unit tests
bundle exec rake test TEST=test/lib/better_authy/token_hasher_test.rb
bundle exec rake test TEST=test/lib/better_authy/password_hasher_test.rb

# Security tests
bundle exec rake test TEST=test/security/timing_attack_test.rb

# Manual testing
rails console
> token = BetterAuthy::TokenHasher.generate_token(format: :uuid)
> digest = BetterAuthy::TokenHasher.hash_token(token)
> digest.length  # => 64 (SHA256 hex)
> BetterAuthy::TokenHasher.verify_token(token, digest)  # => true
> BetterAuthy::TokenHasher.verify_token('wrong', digest)  # => false

> code = BetterAuthy::PasswordHasher.generate_recovery_code
> hash = BetterAuthy::PasswordHasher.hash_secret(code)
> hash.start_with?('$2a$')  # => true (bcrypt)
> BetterAuthy::PasswordHasher.verify_secret(code, hash)  # => true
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
1. Proceed to [Phase 07: SMS Passwordless](./07_sms_passwordless.md)
2. All future features will use these hashing/encryption utilities
3. Core authentication is now secure and ready for additional features

## Notes

- Never log raw tokens - always log hashed versions
- Use different hashing strategies for different use cases (lookup vs password)
- Document key rotation procedure for operations team
- Consider using hardware security module (HSM) for key storage in high-security environments

## References

- features.md lines 5008-5055 (Token Hashing)
- features.md lines 4945-5006 (Encryption)
- features.md lines 6310-6354 (Phase 2-3 implementation)
