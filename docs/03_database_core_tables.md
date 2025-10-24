# Phase 03: Database Schema - Core Tables Detail

**Priority**: HIGH
**Estimated Time**: 2-3 days
**Dependencies**: Phase 02 (Base Generators)
**Rails Version**: 8.1+

## Overview

This phase focuses on refining and documenting the 6 core database tables created in Phase 02. We'll add additional indexes, constraints, and ensure optimal performance and data integrity.

## Goals

1. Review and optimize all core table schemas
2. Add missing indexes for query performance
3. Add database constraints for data integrity
4. Add database-level validations where appropriate
5. Document schema decisions

## Core Tables

### 1. Users Table (or Custom Name)

**Purpose**: Primary authenticatable entity

```ruby
create_table :users do |t|
  # Authentication
  t.string :email, null: false
  t.datetime :email_verified_at

  # Optional fields (added by feature generators later)
  # t.string :password_digest  # Phase 08
  # t.string :sms_number       # Phase 07

  # Activity tracking
  t.datetime :last_sign_in_at
  t.string :last_sign_in_ip, limit: 45  # IPv6 max length
  t.integer :sign_in_count, default: 0, null: false

  # Account status
  t.datetime :suspended_at
  t.datetime :locked_at

  t.timestamps
end

add_index :users, :email, unique: true
add_index :users, :suspended_at  # For filtering suspended users
add_index :users, :locked_at     # For filtering locked users
```

**Implementation Checklist**:
- [ ] Email must be unique and indexed
- [ ] Email must be case-insensitive (handled in application layer)
- [ ] last_sign_in_ip should handle both IPv4 and IPv6 (max 45 chars)
- [ ] sign_in_count defaults to 0
- [ ] Indexes on status columns for filtering
- [ ] NO password_digest or sms_number initially (added later)

**Testing**:
- [ ] Verify unique constraint on email works
- [ ] Test with IPv4 and IPv6 addresses (length)
- [ ] Verify default values
- [ ] Test suspended and locked queries use indexes

---

### 2. Passwordless Challenges Table

**Purpose**: Store magic link/SMS token challenges

```ruby
create_table :passwordless_challenges do |t|
  t.references :user, null: false, foreign_key: true, index: true

  # Token storage (HMAC-SHA256 hashed for lookup)
  t.string :token_digest, null: false, limit: 64

  # Delivery
  t.string :delivery_method, null: false, limit: 10  # 'email' or 'sms'

  # Expiration & verification
  t.datetime :expires_at, null: false
  t.datetime :verified_at

  # Request context
  t.string :request_ip, limit: 45
  t.string :request_user_agent, limit: 500

  t.timestamps
end

add_index :passwordless_challenges, :token_digest, unique: true
add_index :passwordless_challenges, :expires_at  # For cleanup job
add_index :passwordless_challenges, [:user_id, :verified_at]  # For active challenges query
```

**Implementation Checklist**:
- [ ] token_digest is unique and indexed (primary lookup)
- [ ] expires_at indexed for cleanup job performance
- [ ] Composite index on [user_id, verified_at] for "active challenges" query
- [ ] verified_at remains null until challenge is verified
- [ ] delivery_method limited to 10 chars (enum-like)
- [ ] Foreign key constraint on user_id with cascading delete

**Testing**:
- [ ] Verify token_digest uniqueness constraint
- [ ] Test cleanup job uses expires_at index
- [ ] Query active challenges for user (verified_at IS NULL)
- [ ] Test foreign key constraint (delete user cascades)

---

### 3. OTP Settings Table

**Purpose**: Store TOTP/HOTP configuration per user

```ruby
create_table :otp_settings do |t|
  t.references :user, null: false, foreign_key: true, index: { unique: true }

  # Encrypted secret (Rails 7+ encryption)
  t.string :encrypted_secret
  t.string :encrypted_secret_iv

  # TOTP vs HOTP
  t.string :otp_type, null: false, default: 'totp', limit: 10
  t.integer :counter, default: 0  # For HOTP only

  # Status
  t.datetime :enabled_at
  t.datetime :last_used_at
  t.integer :backup_codes_count, default: 10

  t.timestamps
end

# User can only have ONE OTP setting
add_index :otp_settings, :user_id, unique: true
```

**Implementation Checklist**:
- [ ] One OTP setting per user (unique index)
- [ ] encrypted_secret uses Rails 7+ encryption (attribute encryption)
- [ ] otp_type defaults to 'totp'
- [ ] counter only used for HOTP (ignored for TOTP)
- [ ] enabled_at tracks when user enabled 2FA
- [ ] backup_codes_count tracks remaining recovery codes

**Testing**:
- [ ] Verify unique constraint (one per user)
- [ ] Test encryption/decryption of secret
- [ ] Verify defaults (otp_type, counter, backup_codes_count)
- [ ] Test cascade delete (user deleted = otp_setting deleted)

---

### 4. OTP Recovery Codes Table

**Purpose**: Backup codes for OTP recovery

```ruby
create_table :otp_recovery_codes do |t|
  t.references :user, null: false, foreign_key: true, index: true

  # Bcrypt hashed code (cost: 12)
  t.string :code_digest, null: false, limit: 60  # bcrypt max length

  # Usage tracking
  t.datetime :used_at

  t.timestamps
end

add_index :otp_recovery_codes, :code_digest, unique: true
add_index :otp_recovery_codes, [:user_id, :used_at]  # For unused codes query
```

**Implementation Checklist**:
- [ ] code_digest uses bcrypt (cost: 12) - expensive but secure
- [ ] code_digest is unique (prevent duplicate codes)
- [ ] Composite index on [user_id, used_at] for "unused codes" query
- [ ] used_at remains null until code is used (single-use)
- [ ] Foreign key constraint with cascade delete

**Testing**:
- [ ] Verify bcrypt hashing works (code_digest length)
- [ ] Test uniqueness constraint on code_digest
- [ ] Query unused codes (used_at IS NULL)
- [ ] Test single-use (update used_at after verification)

---

### 5. Device Fingerprints Table

**Purpose**: Device recognition and remember-me functionality

```ruby
create_table :device_fingerprints do |t|
  t.references :user, null: false, foreign_key: true, index: true

  # Multi-layer fingerprint (HMAC-SHA256)
  t.string :fingerprint_hash, null: false, limit: 64

  # Remember me token
  t.string :remember_token_digest, limit: 64
  t.datetime :remember_expires_at

  # Usage tracking
  t.datetime :last_used_at

  # Request context
  t.string :request_user_agent, limit: 500
  t.string :request_ip, limit: 45

  t.timestamps
end

add_index :device_fingerprints, :fingerprint_hash
add_index :device_fingerprints, :remember_token_digest, unique: true
add_index :device_fingerprints, [:user_id, :remember_expires_at]  # For cleanup
add_index :device_fingerprints, :last_used_at  # For stale device cleanup
```

**Implementation Checklist**:
- [ ] fingerprint_hash is HMAC-SHA256 of (UA + IP + client hints)
- [ ] remember_token_digest is unique (primary lookup for remember me)
- [ ] remember_expires_at for automatic token expiry
- [ ] Composite index [user_id, remember_expires_at] for cleanup job
- [ ] last_used_at for identifying stale devices

**Testing**:
- [ ] Verify fingerprint_hash generation
- [ ] Test remember_token_digest uniqueness
- [ ] Query expired remember tokens
- [ ] Test cleanup of stale devices (last_used_at < 90 days ago)

---

### 6. Rate Limit Logs Table

**Purpose**: Track rate limiting for brute force protection

```ruby
create_table :rate_limit_logs do |t|
  # No user_id - tracks both authenticated and anonymous requests

  # Action being rate limited
  t.string :action, null: false, limit: 50  # 'passwordless_request', 'otp_verify', etc.

  # Identifier (email, IP, or composite)
  t.string :identifier, null: false, limit: 255

  # Tracking
  t.integer :attempts, default: 1, null: false
  t.datetime :expires_at, null: false

  t.timestamps
end

# Composite unique index for atomic increment
add_index :rate_limit_logs, [:action, :identifier], unique: true, name: 'index_rate_limits_on_action_and_identifier'
add_index :rate_limit_logs, :expires_at  # For cleanup job
```

**Implementation Checklist**:
- [ ] NO foreign key (tracks anonymous + authenticated)
- [ ] Composite unique index on [action, identifier] for atomic increments
- [ ] identifier can be email, IP, or "email:IP" composite
- [ ] attempts incremented atomically via database lock
- [ ] expires_at for automatic cleanup
- [ ] Short table retention (cleaned up after expiry)

**Testing**:
- [ ] Test atomic increment (no race conditions)
- [ ] Verify unique constraint on [action, identifier]
- [ ] Test cleanup job uses expires_at index
- [ ] Test with email identifier
- [ ] Test with IP identifier
- [ ] Test with composite identifier "email:IP"

---

## Additional Schema Improvements

### Foreign Key Constraints

- [ ] All foreign keys should have proper names
- [ ] All foreign keys should cascade on delete (dependent: :destroy)
- [ ] Test cascade behavior (deleting user deletes associated records)

### Indexes for Common Queries

**Add composite indexes for common access patterns**:

- [ ] passwordless_challenges: [user_id, created_at DESC] for "recent challenges"
- [ ] device_fingerprints: [user_id, last_used_at DESC] for "recent devices"
- [ ] otp_recovery_codes: [user_id, created_at DESC] for "generation order"

### Check Constraints (Rails 6.1+, Enhanced in Rails 8.1)

- [ ] Add check constraint: `sign_in_count >= 0`
- [ ] Add check constraint: `backup_codes_count >= 0`
- [ ] Add check constraint: `attempts >= 0`

```ruby
# In migration:
add_check_constraint :users, "sign_in_count >= 0", name: "sign_in_count_non_negative"
add_check_constraint :otp_settings, "backup_codes_count >= 0 AND backup_codes_count <= 10"
add_check_constraint :rate_limit_logs, "attempts >= 0"
```

## Performance Considerations

### Indexes

- [ ] All foreign keys have indexes (Rails default)
- [ ] All lookup columns have indexes (token_digest, fingerprint_hash, etc.)
- [ ] All columns used in WHERE clauses have indexes
- [ ] Cleanup job columns have indexes (expires_at, last_used_at)

### Partitioning (Future Enhancement)

For high-volume tables, consider partitioning:
- [ ] Document partitioning strategy for audit_logs (Phase 12)
- [ ] Document partitioning strategy for rate_limit_logs (if very high traffic)

## Testing Checklist

### Schema Tests

- [ ] Test all table creations
- [ ] Test all indexes exist
- [ ] Test all foreign key constraints
- [ ] Test all check constraints
- [ ] Test default values
- [ ] Test null constraints

### Performance Tests

- [ ] Benchmark token lookup queries
- [ ] Benchmark cleanup queries
- [ ] Benchmark rate limit increment (atomic)
- [ ] Verify indexes are used (EXPLAIN ANALYZE)

### Data Integrity Tests

- [ ] Test foreign key cascades
- [ ] Test unique constraints
- [ ] Test check constraints
- [ ] Test concurrent inserts (rate limiting)

## Documentation

- [ ] Document each table's purpose
- [ ] Document each column's purpose
- [ ] Document all indexes and their usage
- [ ] Document cleanup schedules
- [ ] Add ERD diagram showing relationships

## Acceptance Criteria

- [ ] All 6 core tables exist with proper schema
- [ ] All foreign keys have constraints and cascading delete
- [ ] All necessary indexes exist for performance
- [ ] All check constraints enforce data integrity
- [ ] Schema migrations are reversible
- [ ] Performance tests show indexes are used
- [ ] All tests pass (100% coverage)

## Testing Commands

```bash
# Run migrations
rails db:migrate

# Verify schema
rails db:schema:dump
cat db/schema.rb  # Review generated schema

# Test in console
rails console
> User.connection.indexes(:users)  # => List all indexes
> User.connection.foreign_keys(:passwordless_challenges)  # => Verify FK

# Test constraints
> User.create!(email: 'test@example.com', sign_in_count: -1)  # Should fail

# Performance test
> User.connection.execute("EXPLAIN ANALYZE SELECT * FROM passwordless_challenges WHERE token_digest = 'xyz'")
# Verify index is used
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
1. Proceed to [Phase 04: Passwordless Authentication (Email)](./04_passwordless_email.md)
2. Core schema is optimized and ready for authentication logic
3. Begin implementing service layer

## Notes

- Use `structure.sql` instead of `schema.rb` if using advanced DB features
- Test migrations in both development and test environments
- Consider adding database comments for column documentation
- Run `rails db:migrate` then `rails db:rollback STEP=6` to verify reversibility

## References

- features.md lines 765-1068 (Core Tables Detail)
- features.md lines 564-762 (Database Schema Strategy)
