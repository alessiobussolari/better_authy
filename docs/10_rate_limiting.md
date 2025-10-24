# Phase 10: Rate Limiting

**Priority**: HIGH - Security Critical
**Estimated Time**: 3-4 days
**Dependencies**: Phase 03 (Database - rate_limit_logs table)
**Rails Version**: 8.1+

## Overview

Implement comprehensive rate limiting to protect against brute force attacks, credential stuffing, and API abuse.

## Goals

1. Implement RateLimiterService with atomic operations
2. Add per-action rate limiting (passwordless, password, OTP, etc.)
3. Support multiple identifier types (email, IP, composite)
4. Prevent race conditions with database locks
5. Configurable thresholds per action

## Implementation Checklist

### Rate Limiter Service

```ruby
module BetterAuthy
  module Services
    class RateLimiterService
      ACTIONS = {
        'passwordless_request' => { limit: 5, period: 15.minutes },
        'password_auth' => { limit: 5, period: 15.minutes },
        'otp_verify' => { limit: 5, period: 15.minutes },
        'password_reset' => { limit: 3, period: 1.hour }
      }.freeze

      def self.limited?(identifier:, action:)
        config = ACTIONS[action] || { limit: 10, period: 1.hour }

        log = RateLimitLog.find_or_create_by!(action: action, identifier: identifier) do |l|
          l.attempts = 0
          l.expires_at = config[:period].from_now
        end

        # Check if rate limit exceeded
        if log.expires_at < Time.current
          # Reset if expired
          log.update!(attempts: 0, expires_at: config[:period].from_now)
          false
        elsif log.attempts >= config[:limit]
          true # Rate limited
        else
          false
        end
      end

      def self.increment(identifier:, action:)
        config = ACTIONS[action] || { limit: 10, period: 1.hour }

        log = RateLimitLog.lock.find_or_initialize_by(action: action, identifier: identifier)

        if log.new_record? || log.expires_at < Time.current
          log.assign_attributes(
            attempts: 1,
            expires_at: config[:period].from_now
          )
        else
          log.attempts += 1
        end

        log.save!
      end

      def self.reset(identifier:, action:)
        RateLimitLog.where(action: action, identifier: identifier).delete_all
      end
    end
  end
end
```

### Cleanup Job

```ruby
module BetterAuthy
  class CleanupRateLimitsJob < ApplicationJob
    def perform
      RateLimitLog.where('expires_at < ?', Time.current).delete_all
    end
  end
end
```

## Testing

- [ ] Test atomic increment (no race conditions)
- [ ] Test rate limit enforcement
- [ ] Test reset after expiry
- [ ] Test different actions have different limits

## Acceptance Criteria

- [ ] Rate limiting works for all actions
- [ ] No race conditions in concurrent requests
- [ ] Expired logs are cleaned up
- [ ] Configuration allows custom thresholds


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

- features.md lines 1798-1935 (Rate Limiting)
