# Phase 02: Base Generators & Initializer

**Priority**: HIGH
**Estimated Time**: 3-4 days
**Dependencies**: Phase 01 (Model Name Customization)
**Rails Version**: 8.1+

## Overview

Create the core generator infrastructure that will create migrations, models, and handle uninstallation. These generators must read from the configuration system built in Phase 01.

## Goals

1. Create migrations generator that respects custom model names
2. Generate 6 core tables with proper naming
3. Create base models with correct associations
4. Implement uninstall generator for cleanup
5. Ensure all generators are reversible

## Implementation Checklist

### 1. Migrations Generator

- [ ] Create `lib/generators/better_authy/migrations_generator.rb`
  - [ ] Read user model name from `BetterAuthy.configuration`
  - [ ] Read organization model name from configuration
  - [ ] Generate 6 core migration files with timestamps
  - [ ] Use dynamic table names and foreign keys
  - [ ] Make all migrations reversible

```ruby
# Example structure:
module BetterAuthy
  module Generators
    class MigrationsGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def check_configuration
        unless File.exist?("config/initializers/better_authy.rb")
          raise "Run 'rails g better_authy:install' first"
        end
      end

      def create_migrations
        migration_template "create_users.rb.tt",
          "db/migrate/create_#{user_table_name}.rb"

        migration_template "create_passwordless_challenges.rb.tt",
          "db/migrate/create_#{passwordless_table_name}.rb"

        # ... 4 more migrations
      end

      private

      def user_class_name
        BetterAuthy.configuration.user_class_name
      end

      def user_table_name
        BetterAuthy.configuration.user_table_name
      end

      # ... helper methods for all model names
    end
  end
end
```

### 2. Migration Templates

Create migration templates in `lib/generators/better_authy/templates/`:

#### 2.1 Create Users Table

- [ ] Create `create_users.rb.tt`
  - [ ] Table name from configuration
  - [ ] Columns: email (unique, indexed), email_verified_at, last_sign_in_at, last_sign_in_ip, sign_in_count, suspended_at, locked_at, timestamps
  - [ ] NO password_digest or sms_number (added by optional generators)
  - [ ] Reversible

```ruby
# Example template:
class Create<%= user_class_name.pluralize %> < ActiveRecord::Migration[8.1]
  def change
    create_table :<%= user_table_name %> do |t|
      t.string :email, null: false
      t.datetime :email_verified_at
      t.datetime :last_sign_in_at
      t.string :last_sign_in_ip
      t.integer :sign_in_count, default: 0
      t.datetime :suspended_at
      t.datetime :locked_at

      t.timestamps
    end

    add_index :<%= user_table_name %>, :email, unique: true
  end
end
```

#### 2.2 Create Passwordless Challenges Table

- [ ] Create `create_passwordless_challenges.rb.tt`
  - [ ] Foreign key to user table
  - [ ] Columns: token_digest, delivery_method, expires_at, verified_at, request_ip, request_user_agent
  - [ ] Index on token_digest
  - [ ] Index on foreign key
  - [ ] Index on expires_at (for cleanup)

```ruby
# Example:
class Create<%= passwordless_challenge_class_name.pluralize %> < ActiveRecord::Migration[8.1]
  def change
    create_table :<%= passwordless_challenge_table_name %> do |t|
      t.references :<%= user_class_name.underscore %>, null: false, foreign_key: { to_table: :<%= user_table_name %> }
      t.string :token_digest, null: false
      t.string :delivery_method, null: false # 'email' or 'sms'
      t.datetime :expires_at, null: false
      t.datetime :verified_at
      t.string :request_ip
      t.string :request_user_agent

      t.timestamps
    end

    add_index :<%= passwordless_challenge_table_name %>, :token_digest, unique: true
    add_index :<%= passwordless_challenge_table_name %>, :expires_at
  end
end
```

#### 2.3 Create OTP Settings Table

- [ ] Create `create_otp_settings.rb.tt`
  - [ ] Foreign key to user table (unique - one setting per user)
  - [ ] Columns: encrypted_secret, encrypted_secret_iv, otp_type ('totp' or 'hotp'), counter (for HOTP), enabled_at, last_used_at, backup_codes_count
  - [ ] Uses Rails 7+ encryption

#### 2.4 Create OTP Recovery Codes Table

- [ ] Create `create_otp_recovery_codes.rb.tt`
  - [ ] Foreign key to user table
  - [ ] Columns: code_digest (bcrypt hashed), used_at
  - [ ] Index on code_digest
  - [ ] Index on foreign key

#### 2.5 Create Device Fingerprints Table

- [ ] Create `create_device_fingerprints.rb.tt`
  - [ ] Foreign key to user table
  - [ ] Columns: fingerprint_hash, remember_token_digest, remember_expires_at, last_used_at, request_user_agent, request_ip
  - [ ] Index on fingerprint_hash
  - [ ] Index on remember_token_digest
  - [ ] Index on foreign key

#### 2.6 Create Rate Limit Logs Table

- [ ] Create `create_rate_limit_logs.rb.tt`
  - [ ] NO foreign key (tracks anonymous + authenticated)
  - [ ] Columns: action (e.g., 'passwordless_request'), identifier (email or IP), attempts, expires_at
  - [ ] Composite unique index on [action, identifier]
  - [ ] Index on expires_at (for cleanup)

### 3. Model Generator

- [ ] Create `lib/generators/better_authy/models_generator.rb`
  - [ ] Generate primary user model
  - [ ] Generate 5 associated models
  - [ ] Include proper concerns and associations
  - [ ] Use dynamic class names from configuration

#### 3.1 User Model Template

- [ ] Create `app/models/user.rb.tt`
  - [ ] Inherit from ApplicationRecord
  - [ ] Include `BetterAuthy::Authenticatable` concern
  - [ ] Email validation (format, presence, uniqueness)
  - [ ] has_many associations to all related models

```ruby
# Example:
class <%= user_class_name %> < ApplicationRecord
  include BetterAuthy::Authenticatable

  validates :email, presence: true, uniqueness: { case_sensitive: false },
                   format: { with: URI::MailTo::EMAIL_REGEXP }

  has_many :<%= passwordless_challenge_table_name %>,
           class_name: '<%= passwordless_challenge_class_name %>',
           foreign_key: '<%= user_foreign_key %>',
           dependent: :destroy

  has_many :<%= otp_setting_table_name %>,
           class_name: '<%= otp_setting_class_name %>',
           foreign_key: '<%= user_foreign_key %>',
           dependent: :destroy

  # ... more associations

  def suspended?
    suspended_at.present? && suspended_at <= Time.current
  end

  def locked?
    locked_at.present?
  end
end
```

#### 3.2 Associated Model Templates

- [ ] Create templates for:
  - [ ] PasswordlessChallenge model
  - [ ] OtpSetting model
  - [ ] OtpRecoveryCode model
  - [ ] DeviceFingerprint model
  - [ ] RateLimitLog model

Each with:
- [ ] belongs_to user (with correct foreign key)
- [ ] Validations
- [ ] Scopes (active, expired, etc.)

### 4. Uninstall Generator

- [ ] Create `lib/generators/better_authy/uninstall_generator.rb`
  - [ ] Remove initializer
  - [ ] Optional: remove migrations (with confirmation)
  - [ ] Optional: remove models (with confirmation)
  - [ ] Display cleanup instructions

```ruby
# Example:
module BetterAuthy
  module Generators
    class UninstallGenerator < Rails::Generators::Base
      def remove_initializer
        remove_file "config/initializers/better_authy.rb"
      end

      def instructions
        say "BetterAuthy configuration removed.", :green
        say ""
        say "To complete uninstallation:"
        say "  1. Remove migrations: rm db/migrate/*better_auth*.rb"
        say "  2. Remove models: rm app/models/{user,passwordless_challenge,...}.rb"
        say "  3. Rollback migrations: rails db:rollback STEP=6"
        say "  4. Remove from Gemfile: gem 'better_authy'"
      end
    end
  end
end
```

### 5. Generator Helpers Module

- [ ] Create `lib/better_authy/generator_helpers.rb`
  - [ ] Shared methods for all generators
  - [ ] Model name accessors
  - [ ] Table name accessors
  - [ ] Foreign key accessors
  - [ ] Timestamp helpers for migrations

```ruby
# Example:
module BetterAuthy
  module GeneratorHelpers
    def user_class_name
      BetterAuthy.configuration.user_class_name
    end

    def user_table_name
      BetterAuthy.configuration.user_table_name
    end

    def user_foreign_key
      BetterAuthy.configuration.user_foreign_key
    end

    # ... methods for all 15 models

    def migration_version
      "[#{Rails::VERSION::MAJOR}.#{Rails::VERSION::MINOR}]"
    end
  end
end
```

### 6. Testing

#### 6.1 Migrations Generator Tests

- [ ] Test with default User model
  - [ ] Verify 6 migrations created
  - [ ] Verify table names are correct (users, passwordless_challenges, etc.)
  - [ ] Verify foreign keys reference 'users'

- [ ] Test with custom Admin model
  - [ ] Run after Phase 01 setup: `rails g better_authy:install Admin`
  - [ ] Generate migrations: `rails g better_authy:migrations`
  - [ ] Verify table names use 'admins' prefix
  - [ ] Verify foreign keys reference 'admins'

- [ ] Test migration reversibility
  - [ ] Run: `rails db:migrate`
  - [ ] Run: `rails db:rollback STEP=6`
  - [ ] Verify all tables dropped
  - [ ] Verify no errors

#### 6.2 Models Generator Tests

- [ ] Test model generation with default names
  - [ ] Verify User model created with correct associations
  - [ ] Verify all 5 associated models created

- [ ] Test model generation with custom names
  - [ ] Verify Admin model created
  - [ ] Verify AdminPasswordlessChallenge has belongs_to :admin

- [ ] Test associations
  - [ ] Create user and associated records
  - [ ] Verify `user.passwordless_challenges` returns correct association
  - [ ] Verify dependent: :destroy works

#### 6.3 Uninstall Generator Tests

- [ ] Test uninstall
  - [ ] Run: `rails g better_authy:uninstall`
  - [ ] Verify initializer removed
  - [ ] Verify instructions displayed

### 7. Documentation

- [ ] Document migrations generator
  ```bash
  rails g better_authy:migrations
  ```
- [ ] Document models generator (if separate)
- [ ] Document uninstall process
- [ ] Add migration reversibility notes
- [ ] Document all table schemas with column descriptions

## Acceptance Criteria

- [ ] `rails g better_authy:migrations` creates 6 migration files
- [ ] Migrations use custom model names from Phase 01 configuration
- [ ] All migrations are reversible (up and down)
- [ ] `rails db:migrate` succeeds without errors
- [ ] `rails db:rollback STEP=6` removes all tables
- [ ] User model has correct associations for all related models
- [ ] Foreign keys correctly reference custom table names
- [ ] Generator errors gracefully if install hasn't been run
- [ ] `rails g better_authy:uninstall` removes configuration
- [ ] All tests pass (100% coverage)

## Testing Commands

```bash
# Setup
cd test/dummy
rails g better_authy:install Admin
rails g better_authy:migrations

# Test migrations
rails db:migrate
rails console
> Admin.connection.table_exists?(:admins)  # => true
> AdminPasswordlessChallenge.connection.table_exists?(:admin_passwordless_challenges)  # => true

# Test reversibility
rails db:rollback STEP=6
rails console
> Admin.connection.table_exists?(:admins)  # => false

# Test models
rails db:migrate
rails console
> admin = Admin.create!(email: 'test@example.com')
> admin.admin_passwordless_challenges.create!(token_digest: 'xyz', delivery_method: 'email', expires_at: 1.hour.from_now)
> admin.admin_passwordless_challenges.count  # => 1

# Test uninstall
rails g better_authy:uninstall
ls config/initializers/better_authy.rb  # => should not exist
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
1. Proceed to [Phase 03: Database Schema - Core Tables](./03_database_core_tables.md)
2. Begin implementing authentication services
3. Core schema is now in place for all features

## Notes

- All generators must check for initializer existence first
- Use `migration_template` for proper timestamp generation
- Test with both User and custom model names (e.g., Admin)
- Ensure foreign key constraints are properly named
- All migrations must be reversible (no manual `down` methods needed)

## References

- features.md lines 564-762 (Database Schema & Migration Strategy)
- features.md lines 6283-6308 (Phase 1 implementation roadmap)
