# Phase 01: Model Name Customization System

**Priority**: CRITICAL - MUST BE IMPLEMENTED FIRST
**Estimated Time**: 3-5 days
**Dependencies**: None
**Rails Version**: 8.1+

## Overview

This is the foundational feature that enables BetterAuthy to support custom model names (e.g., `Admin`, `Account`, `Member` instead of `User`). ALL other features depend on this system.

### Why This Is Critical

- Every migration, model, controller, route, and helper must adapt to custom names
- Cannot be retrofitted later without major refactoring
- Defines the architecture for the entire gem

## Goals

1. Allow installation with custom primary model: `rails g better_auth:install Admin`
2. Allow custom multi-tenancy model: `rails g better_auth:install User Team`
3. Store configuration in initializer (read-only after generation)
4. Dynamically generate all model names, table names, and foreign keys
5. Support 15+ configurable models (User, PasswordlessChallenge, OtpSetting, etc.)

## Implementation Checklist

### 1. Configuration System

- [ ] Create `lib/better_authy/configuration.rb`
  - [ ] Define `Configuration` class with model name attributes
  - [ ] Implement `user_class_name` (default: "User")
  - [ ] Implement `organization_class_name` (default: "Organization")
  - [ ] Add derived model names (e.g., `passwordless_challenge_class_name` from `user_class_name`)
  - [ ] Add helper methods: `user_table_name`, `user_foreign_key`, etc.
  - [ ] Make configuration frozen after initialization (read-only)

```ruby
# Example structure:
module BetterAuthy
  class Configuration
    attr_accessor :user_class_name, :organization_class_name

    def initialize
      @user_class_name = "User"
      @organization_class_name = "Organization"
      freeze_after_install = false
    end

    def user_table_name
      user_class_name.tableize
    end

    def user_foreign_key
      "#{user_class_name.underscore}_id"
    end

    def passwordless_challenge_class_name
      "#{user_class_name}PasswordlessChallenge"
    end

    # ... and 13 more derived model names
  end
end
```

- [ ] Create module-level accessor: `BetterAuthy.configuration`
- [ ] Create `BetterAuthy.configure` block method

### 2. Install Generator

- [ ] Create `lib/generators/better_authy/install_generator.rb`
  - [ ] Accept optional arguments: `[USER_MODEL]` and `[ORGANIZATION_MODEL]`
  - [ ] Default to "User" and "Organization" if not provided
  - [ ] Generate `config/initializers/better_authy.rb`
  - [ ] Write configuration with custom model names
  - [ ] Display post-install instructions
  - [ ] Warn if model names conflict with existing classes

```ruby
# Example generator:
module BetterAuthy
  module Generators
    class InstallGenerator < Rails::Generators::Base
      argument :user_model, type: :string, default: "User"
      argument :organization_model, type: :string, default: "Organization"

      def create_initializer
        template "initializer.rb.tt", "config/initializers/better_authy.rb"
      end

      def show_instructions
        say "BetterAuthy installed with:"
        say "  Primary model: #{user_model}"
        say "  Organization model: #{organization_model}"
        say ""
        say "Next steps:"
        say "  1. Review config/initializers/better_authy.rb"
        say "  2. Run: rails g better_authy:migrations"
        say "  3. Run: rails db:migrate"
      end
    end
  end
end
```

### 3. Initializer Template

- [ ] Create `lib/generators/better_authy/templates/initializer.rb.tt`
  - [ ] Set `config.user_class_name` from generator argument
  - [ ] Set `config.organization_class_name` from generator argument
  - [ ] Include all configuration options (documented but with sensible defaults)
  - [ ] Add comments explaining that model names are read-only

```erb
# Example template:
BetterAuthy.configure do |config|
  # Model Names (READ-ONLY - set during installation)
  config.user_class_name = "<%= user_model %>"
  config.organization_class_name = "<%= organization_model %>"

  # Feature Toggles
  # config.passwordless_email_enabled = true
  # config.passwordless_sms_enabled = false
  # config.password_enabled = false

  # ... (all other config options with defaults)
end
```

### 4. Name Helper Module

- [ ] Create `lib/better_authy/model_names.rb`
  - [ ] Provide methods for all 15 model names
  - [ ] Provide methods for all table names
  - [ ] Provide methods for all foreign keys
  - [ ] Ensure Rails pluralization rules are applied correctly

```ruby
# Example:
module BetterAuthy
  module ModelNames
    def self.user_class
      BetterAuthy.configuration.user_class_name.constantize
    end

    def self.all_model_names
      [
        :user,
        :passwordless_challenge,
        :otp_setting,
        :otp_recovery_code,
        :device_fingerprint,
        :session,
        :oauth_identity,
        :webauthn_credential,
        :organization,
        :organization_member,
        :organization_invitation,
        :audit_log,
        :rate_limit_log,
        :webhook_endpoint,
        :webhook_delivery,
        :notification
      ]
    end
  end
end
```

### 5. Testing

- [ ] Test default installation (no arguments)
  - [ ] Verify initializer created with "User" and "Organization"
  - [ ] Verify configuration accessible via `BetterAuthy.configuration`

- [ ] Test custom primary model
  - [ ] Run: `rails g better_authy:install Admin`
  - [ ] Verify `user_class_name = "Admin"`
  - [ ] Verify derived names: `AdminPasswordlessChallenge`, `AdminOtpSetting`, etc.
  - [ ] Verify table names: `admins`, `admin_passwordless_challenges`, etc.
  - [ ] Verify foreign keys: `admin_id`

- [ ] Test custom multi-tenancy model
  - [ ] Run: `rails g better_authy:install User Team`
  - [ ] Verify `organization_class_name = "Team"`
  - [ ] Verify derived names: `Team`, `TeamMember`, `TeamInvitation`
  - [ ] Verify table names: `teams`, `team_members`, `team_invitations`

- [ ] Test both custom models
  - [ ] Run: `rails g better_authy:install Account Workspace`
  - [ ] Verify all names are derived from "Account" and "Workspace"

- [ ] Test edge cases
  - [ ] Plural model name (should warn or reject: "Users" → "userses" table)
  - [ ] Reserved keyword (should warn: "Class", "Module")
  - [ ] Conflicting model name (should warn if class already exists)

### 6. Documentation

- [ ] Add RDoc comments to all public methods
- [ ] Create example in README:
  ```bash
  # Default
  rails g better_authy:install

  # Custom primary model
  rails g better_authy:install Admin

  # Custom both models
  rails g better_authy:install Account Workspace
  ```
- [ ] Document naming conventions (singular, capitalized)
- [ ] Document that names cannot be changed after installation
- [ ] Document all 15 derived model names

## Acceptance Criteria

- [ ] `rails g better_authy:install` creates initializer with User/Organization
- [ ] `rails g better_authy:install Admin` creates initializer with Admin as primary
- [ ] `rails g better_authy:install User Team` uses Team for organizations
- [ ] `BetterAuthy.configuration.user_table_name` returns correct pluralized table name
- [ ] `BetterAuthy.configuration.user_foreign_key` returns correct foreign key
- [ ] All 15 model names are dynamically derived from config
- [ ] Generator warns if model name is plural or reserved keyword
- [ ] Configuration is frozen after initializer loads (read-only)
- [ ] All tests pass (100% coverage for this module)

## Testing Commands

```bash
# Unit tests
bundle exec rake test TEST=test/lib/better_authy/configuration_test.rb
bundle exec rake test TEST=test/generators/install_generator_test.rb

# Integration test
cd test/dummy
rails g better_authy:install Admin
cat config/initializers/better_authy.rb
rails console
> BetterAuthy.configuration.user_class_name  # => "Admin"
> BetterAuthy.configuration.user_table_name  # => "admins"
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
1. Proceed to [Phase 02: Base Generators](./02_base_generators.md)
2. All subsequent generators will read from this configuration
3. Migrations will use the configured model names
4. Models, controllers, routes will all respect the naming

## Notes

- **Do NOT proceed** to any other phase until this is complete and tested
- This architecture decision affects every line of code in the gem
- If this is implemented incorrectly, the entire gem must be refactored
- Test thoroughly with multiple custom name combinations

## References

- features.md lines 17-562 (Model & Table Name Customization)
- features.md lines 6283-6308 (Phase 1 implementation roadmap)
