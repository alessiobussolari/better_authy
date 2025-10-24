# Phase 13: View & Controller Generators

**Priority**: HIGH - Developer Experience
**Estimated Time**: 5-7 days
**Dependencies**: Phases 04-12 (All Core Features)
**Rails Version**: 8.1+

## Overview

Generate views and controllers for all authentication flows, allowing developers to customize UI while providing sensible defaults.

## Goals

1. Create view generator for all authentication flows
2. Support multiple CSS frameworks (Tailwind, Bootstrap, None)
3. Generate Stimulus controllers for enhanced UX
4. Provide accessible, responsive templates
5. Include i18n-ready views

## Generated Views

### Authentication Views
- `auth/sessions/new` - Sign in (password + passwordless options)
- `auth/registrations/new` - User registration
- `auth/passwords/new` - Request password reset
- `auth/passwords/edit` - Reset password form
- `auth/passwordless/new` - Request magic link/SMS
- `auth/confirmations/edit` - Email confirmation

### Account Management
- `auth/devices/index` - Manage trusted devices
- `auth/sessions/index` - Active sessions
- `auth/otp/new` - Setup 2FA
- `auth/profile/edit` - Account settings

### Stimulus Controllers
- `better-authy--otp-input` - Auto-advance OTP input
- `better-authy--password-strength` - Live password strength
- `better-authy--webauthn` - Passkey registration

## Generator Command

```bash
# Generate all views
rails g better_authy:views

# Generate specific views
rails g better_authy:views sessions passwords

# With framework
rails g better_authy:views --css=tailwind
rails g better_authy:views --css=bootstrap
```

## Testing

- [ ] Test view generation
- [ ] Test Stimulus controllers
- [ ] Test accessibility (WCAG 2.1 AA)
- [ ] Test responsive design

## Acceptance Criteria

- [ ] All views are generated correctly
- [ ] Views are customizable
- [ ] Stimulus controllers enhance UX
- [ ] Views are accessible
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

Proceed to [Phase 14: Helper Methods & Testing Support](./14_helpers_testing.md)

## References

- features.md lines 5274-5615 (Views & Controllers Generation)
