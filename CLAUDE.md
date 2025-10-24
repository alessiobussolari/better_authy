# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

BetterAuthy (currently being developed as `better_authy`) is a Rails Engine gem that provides passwordless-first authentication for Rails 8.1+ applications. The gem is in early development stage and follows Rails 8.1+ conventions.

### Core Architecture

**Rails Engine Structure**:
- This is a mountable Rails Engine, not a standalone Rails app
- The engine is defined in `lib/better_authy/engine.rb` and inherits from `::Rails::Engine`
- Main module entry point: `lib/better_authy.rb`
- Routes are mounted via the engine and defined in `config/routes.rb`

**Key Design Philosophy** (from features.md):
- **Passwordless First**: No password storage by default, reducing security risks
- **Multi-Factor Ready**: TOTP/HOTP support with recovery codes
- **Device Intelligence**: Smart device recognition with remember-me functionality
- **Security by Default**: Rate limiting, encryption, and audit logging built-in
- **Fully Customizable Model Names**: Users can install with custom model names (e.g., `Admin`, `Account`, `Member`) instead of being forced to use `User`

### Model Naming Flexibility

BetterAuthy allows complete customization of all model and table names during installation:

```bash
# Default installation (User + Organization)
rails g better_auth:install

# Custom primary model
rails g better_auth:install Admin

# Custom primary + multi-tenancy models
rails g better_auth:install Account Workspace
```

All 15+ BetterAuth models are automatically renamed based on the primary model:
- Primary: `User` → `Admin`, `Account`, `Member`, etc.
- Associations: `PasswordlessChallenge` → `AdminPasswordlessChallenge`
- Sessions: `Session` → `AdminSession`
- Devices: `DeviceFingerprint` → `AdminDeviceFingerprint`
- Multi-tenancy: `Organization` (default) → `Team`, `Workspace`, `Company`, etc.

Table names follow Rails pluralization conventions (`Admin` → `admins`, `AdminOtpSetting` → `admin_otp_settings`).

### Migration Strategy

BetterAuthy uses a config-first, modular migration approach:

1. **Install generator**: Creates initializer with model names (read-only after generation)
2. **Edit config**: Review options in `config/initializers/better_auth.rb`
3. **Base migrations**: `rails g better_auth:migrations` creates 6 core tables
4. **Optional features**: Add-on generators for SMS, sessions, teams, OAuth, etc.

Core tables (with custom naming support):
- `users` (or custom name like `admins`) - Email-only passwordless initially
- `passwordless_challenges` - Magic links/SMS tokens
- `otp_settings` - TOTP/HOTP configuration
- `otp_recovery_codes` - Backup codes
- `device_fingerprints` - Device recognition + remember me
- `rate_limit_logs` - Anti-brute force

## Development Commands

### Testing

**Run all tests**:
```bash
bundle exec rake test
```

**Run a specific test file**:
```bash
bundle exec ruby -Itest test/better_authy_test.rb
```

**Run a specific test case**:
```bash
bundle exec ruby -Itest test/better_authy_test.rb -n test_it_has_a_version_number
```

### Linting

**Run RuboCop** (using Rails Omakase styling):
```bash
bundle exec rubocop
```

**Auto-correct offenses**:
```bash
bundle exec rubocop -a
```

### Dummy Application

A test Rails app exists at `test/dummy/` for testing the engine in context:

**Start the dummy app server**:
```bash
cd test/dummy && bundle exec rails server
```

**Run dummy app console**:
```bash
cd test/dummy && bundle exec rails console
```

**Run migrations in dummy app**:
```bash
cd test/dummy && bundle exec rails db:migrate
```

### Gem Tasks

**Build the gem**:
```bash
bundle exec rake build
```

**Install the gem locally**:
```bash
bundle exec rake install
```

**Release the gem** (requires proper credentials):
```bash
bundle exec rake release
```

## Code Organization

### Directory Structure

```
lib/better_authy/          # Core engine code
  ├── engine.rb            # Rails engine definition
  └── version.rb           # Gem version constant

test/                      # Test suite
  ├── test_helper.rb       # Test configuration
  ├── better_authy_test.rb # Main gem tests
  ├── integration/         # Integration tests
  ├── controllers/         # Controller tests
  ├── models/              # Model tests
  ├── helpers/             # Helper tests
  ├── mailers/             # Mailer tests
  ├── fixtures/            # Test fixtures
  └── dummy/               # Test Rails application

app/                       # Engine components (when implemented)
  ├── controllers/
  ├── models/
  ├── views/
  └── helpers/

config/                    # Engine configuration
  └── routes.rb           # Engine routes

better_authy.gemspec       # Gem specification
```

### Important Files

- **lib/better_authy.rb**: Main entry point, requires engine and version
- **lib/better_authy/engine.rb**: Defines the Rails engine
- **better_authy.gemspec**: Gem dependencies (requires Rails >= 8.1.0)
- **.rubocop.yml**: Inherits from rubocop-rails-omakase
- **features.md**: Comprehensive feature specification (7104 lines) - consult this for detailed architecture decisions

## Coding Standards

- Follow **Rails Omakase** RuboCop style guide (rubocop-rails-omakase)
- Use Rails 8.1+ conventions and features
- All code must be compatible with the Rails Engine structure
- Models should be namespaced under `BetterAuthy::` when appropriate

## Testing Notes

- Tests use standard Rails test framework (not RSpec)
- Test helper loads the dummy Rails app environment
- Fixtures are loaded from `test/fixtures/`
- Integration tests verify engine mounting and route behavior

## Dependencies

**Runtime**:
- Rails >= 8.1.0

**Development**:
- puma (server)
- pg (PostgreSQL)
- propshaft (asset pipeline)
- rubocop-rails-omakase (linting)
