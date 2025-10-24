# Phase 12: Audit Logging

**Priority**: MEDIUM - Security & Compliance
**Estimated Time**: 3-4 days
**Dependencies**: Phase 03 (Database), Phase 05 (Authentication)
**Rails Version**: 8.1+

## Overview

Implement comprehensive audit logging for security events, user actions, and administrative operations. Essential for compliance (SOC 2, GDPR, HIPAA) and security investigations.

## Goals

1. Add audit_logs generator and table
2. Implement AuditLogService
3. Log 29 event types (authentication, OTP, device, team events)
4. Store metadata (IP, User-Agent, request data)
5. Add partitioning strategy for high volume
6. Implement log querying and filtering

## Implementation Checklist

### 1. Audit Logs Generator

```bash
rails g better_authy:add_audit_log
```

**Migration**:

```ruby
class CreateAuditLogs < ActiveRecord::Migration[8.1]
  def change
    create_table :audit_logs do |t|
      t.references :user, foreign_key: true, index: true
      t.string :event_type, null: false
      t.string :resource_type
      t.bigint :resource_id
      t.jsonb :metadata, default: {}
      t.string :ip_address
      t.string :user_agent
      t.timestamps
    end

    add_index :audit_logs, :event_type
    add_index :audit_logs, [:resource_type, :resource_id]
    add_index :audit_logs, :created_at
  end
end
```

### 2. Audit Log Service

```ruby
module BetterAuthy
  module Services
    class AuditLogService
      EVENT_TYPES = %w[
        user.signed_in user.signed_out user.created user.suspended
        passwordless.requested passwordless.verified
        password.changed password.reset_requested password.reset_completed
        otp.enabled otp.disabled otp.verified otp.recovery_code_used
        device.recognized device.remembered device.forgotten device.revoked
        session.created session.destroyed
        oauth.connected oauth.disconnected
        webauthn.created webauthn.used webauthn.removed
        team.created team.member_added team.member_removed team.role_changed
      ].freeze

      def self.log(event_type:, user: nil, resource: nil, metadata: {}, request: nil)
        return unless BetterAuthy.configuration.audit_logging_enabled

        raise ArgumentError, "Invalid event type" unless EVENT_TYPES.include?(event_type)

        AuditLog.create!(
          user: user,
          event_type: event_type,
          resource_type: resource&.class&.name,
          resource_id: resource&.id,
          metadata: metadata,
          ip_address: request&.remote_ip,
          user_agent: request&.user_agent
        )
      rescue => e
        Rails.logger.error("Audit log failed: #{e.message}")
        # Fail silently to not interrupt user actions
      end

      def self.query(user: nil, event_type: nil, start_date: nil, end_date: nil)
        logs = AuditLog.all
        logs = logs.where(user: user) if user
        logs = logs.where(event_type: event_type) if event_type
        logs = logs.where('created_at >= ?', start_date) if start_date
        logs = logs.where('created_at <= ?', end_date) if end_date
        logs.order(created_at: :desc)
      end
    end
  end
end
```

### 3. Integration with Events

Update Authentication concern to log events:

```ruby
def sign_in(user, remember: false)
  reset_session
  session[:user_id] = user.id
  # ...

  # Audit log
  AuditLogService.log(
    event_type: 'user.signed_in',
    user: user,
    metadata: { remember: remember },
    request: request
  )
end
```

### 4. Cleanup & Archival Job

```ruby
module BetterAuthy
  class CleanupAuditLogsJob < ApplicationJob
    def perform
      retention_period = BetterAuthy.configuration.audit_log_retention_period || 1.year

      # Archive old logs (optional - to S3, etc.)
      old_logs = AuditLog.where('created_at < ?', retention_period.ago)

      if BetterAuthy.configuration.audit_log_archival_enabled
        archive_logs(old_logs)
      end

      # Delete after archival
      old_logs.delete_all
    end

    private

    def archive_logs(logs)
      # Export to S3, etc.
    end
  end
end
```

## Testing

- [ ] Test all 29 event types are logged
- [ ] Test metadata storage (JSONB)
- [ ] Test querying and filtering
- [ ] Test async logging doesn't block requests

## Acceptance Criteria

- [ ] All authentication events are logged
- [ ] Logs include IP, User-Agent, metadata
- [ ] Old logs are archived and cleaned up
- [ ] Querying is performant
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

After completing Phase 12:
1. Proceed to [Phase 13: View & Controller Generators](./13_view_generators.md)
2. Core security features are now complete
3. Ready for developer experience improvements

## References

- features.md lines 1938-1956 (Audit Logging)
