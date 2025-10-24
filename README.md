# BetterAuthy

A modern, passwordless-first authentication solution for Ruby on Rails 8.1+ applications with support for magic links, TOTP/HOTP, device recognition, and comprehensive security features.

## Features

- **Passwordless Authentication**: Magic links via email/SMS
- **Multi-Factor Authentication (MFA)**: TOTP/HOTP support
- **Device Recognition**: Remember trusted devices
- **Session Management**: Comprehensive session handling
- **Organization Support**: Multi-tenancy with role-based access
- **Security Features**: Rate limiting, account locking, IP tracking
- **Customizable**: Adapt model names to your application structure

## Requirements

- Ruby 3.1+
- Rails 8.1+

## Installation

Add this line to your application's Gemfile:

```ruby
gem "better_authy"
```

And then execute:

```bash
$ bundle install
```

## Getting Started

### 1. Install BetterAuthy

Generate the configuration file:

```bash
$ rails generate better_authy:install
```

This creates `config/initializers/better_authy.rb` with default settings.

#### Custom Model Names

If your application uses custom model names (e.g., `Admin` instead of `User`):

```bash
$ rails generate better_authy:install --user-class Admin --organization-class Team
```

### 2. Configuration

Edit `config/initializers/better_authy.rb`:

```ruby
BetterAuthy.configure do |config|
  # The name of your user model class
  # Default: "User"
  config.user_class_name = "User"

  # The name of your organization model class
  # Default: "Organization"
  config.organization_class_name = "Organization"
end
```

**Note**: All models are prefixed with your user class name:
- `User` → `UserPasswordlessChallenge`, table: `user_passwordless_challenges`
- `Admin` → `AdminPasswordlessChallenge`, table: `admin_passwordless_challenges`
- `Person` → `PersonPasswordlessChallenge`, table: `person_passwordless_challenges`
- Supports namespaced models: `Admins::Admin` → `Admins::AdminPasswordlessChallenge`

### 3. Generate Migrations

Generate database migrations for authentication tables:

```bash
$ rails generate better_authy:migrations
$ rails db:migrate
```

This creates 6 core tables (all prefixed with your user class name):

**With default `User` model:**
- `users` - User accounts
- `user_passwordless_challenges` - Magic link tokens
- `user_otp_settings` - TOTP/HOTP configuration
- `user_otp_recovery_codes` - Backup codes for 2FA
- `user_device_fingerprints` - Trusted device tracking
- `user_rate_limit_logs` - Rate limiting data

#### Example with Custom Model Names

```bash
# 1. Install with custom model name
$ rails generate better_authy:install --user-class Admin

# 2. Generate migrations
$ rails generate better_authy:migrations

# This creates tables with "admin" prefix:
# - admins
# - admin_passwordless_challenges
# - admin_otp_settings
# - admin_otp_recovery_codes
# - admin_device_fingerprints
# - admin_rate_limit_logs

# 3. Run migrations
$ rails db:migrate
```

The naming is **always consistent** - all authentication tables use the same prefix as your user model.

## Development

### Running Tests

BetterAuthy uses Minitest for testing. To run the test suite:

```bash
# Run individual test files
$ bundle exec ruby -Itest test/lib/better_authy/configuration_test.rb
$ bundle exec ruby -Itest test/lib/generators/better_authy/install_generator_test.rb
$ bundle exec ruby -Itest test/lib/generators/better_authy/migrations_generator_test.rb
$ bundle exec ruby -Itest test/lib/better_authy/services/passwordless_service_test.rb
$ bundle exec ruby -Itest test/lib/better_authy/authentication_test.rb
$ bundle exec ruby -Itest test/lib/better_authy/token_hasher_test.rb
$ bundle exec ruby -Itest test/lib/better_authy/password_hasher_test.rb

# Or run all tests sequentially
$ bundle exec ruby -Itest test/lib/better_authy/configuration_test.rb && \
  bundle exec ruby -Itest test/lib/generators/better_authy/install_generator_test.rb && \
  bundle exec ruby -Itest test/lib/generators/better_authy/migrations_generator_test.rb && \
  bundle exec ruby -Itest test/lib/better_authy/services/passwordless_service_test.rb && \
  bundle exec ruby -Itest test/lib/better_authy/authentication_test.rb && \
  bundle exec ruby -Itest test/lib/better_authy/token_hasher_test.rb && \
  bundle exec ruby -Itest test/lib/better_authy/password_hasher_test.rb
```

### Testing in the Dummy App

BetterAuthy includes a dummy Rails application for manual testing:

```bash
# Navigate to dummy app
$ cd test/dummy

# Generate configuration
$ bin/rails generate better_authy:install

# Test configuration loading
$ bin/rails runner "puts BetterAuthy.configuration.user_class_name"

# With custom models
$ rm config/initializers/better_authy.rb
$ bin/rails generate better_authy:install --user-class Admin --organization-class Company
$ bin/rails runner "puts BetterAuthy.configuration.user_class_name"
```

### Test Coverage

Current test coverage: **100%** for implemented phases

- Configuration class: 20 tests, 20 assertions
- Install generator: 8 tests, 31 assertions
- Migrations generator: 13 tests, 188 assertions (includes custom model name tests)
- Passwordless service: 11 tests, 16 assertions
- Authentication concern: 23 tests, 35 assertions
- Token hasher: 21 tests, 335 assertions
- Password hasher: 17 tests, 59 assertions

**Total: 113 tests, 684 assertions**

### Running All Tests at Once

To run the complete test suite with a single command:

```bash
# Run all tests and show summary
$ bundle exec ruby -Itest \
  test/lib/better_authy/configuration_test.rb \
  test/lib/generators/better_authy/install_generator_test.rb \
  test/lib/generators/better_authy/migrations_generator_test.rb \
  test/lib/better_authy/services/passwordless_service_test.rb \
  test/lib/better_authy/authentication_test.rb \
  test/lib/better_authy/token_hasher_test.rb \
  test/lib/better_authy/password_hasher_test.rb

# Or use a shell script for convenience
$ for test in test/lib/better_authy/**/*_test.rb test/lib/generators/**/*_test.rb; do
    bundle exec ruby -Itest "$test" || exit 1
  done && echo "✅ All tests passed!"
```

Expected output:
```
113 runs, 684 assertions, 0 failures, 0 errors, 1 skips
✅ All tests passed!
```

### Manual Testing with Dummy App

BetterAuthy includes a complete Rails 8.1 dummy application for integration testing and manual verification.

#### Initial Setup

```bash
# Navigate to dummy app
$ cd test/dummy

# Create and setup test database
$ RAILS_ENV=test bin/rails db:create
$ RAILS_ENV=test bin/rails db:migrate

# Create development database for manual testing
$ bin/rails db:create
$ bin/rails db:migrate

# Start Rails console
$ bin/rails console
```

#### Testing PasswordlessService

Test the passwordless authentication flow in the Rails console:

```ruby
# 1. Create a test user
user = User.create!(email: "test@example.com")
# => #<User id: 1, email: "test@example.com", ...>

# 2. Request a magic link challenge
result = BetterAuthy::Services::PasswordlessService.request_challenge(
  email: "test@example.com",
  delivery_method: "email"
)
# => {:success=>true, :user=>#<User...>, :challenge=>#<UserPasswordlessChallenge...>, :token=>"..."}

# 3. Extract the token (in production, this comes from email)
token = result[:token]
# => "a1b2c3d4-e5f6-7890-abcd-ef1234567890"

# 4. Verify the token
verify_result = BetterAuthy::Services::PasswordlessService.verify_challenge(token: token)
# => {:success=>true, :user=>#<User...>, :challenge=>#<UserPasswordlessChallenge...>}

# 5. Check the challenge was marked as verified
result[:challenge].reload.verified_at
# => 2025-10-24 19:30:45 UTC

# 6. Try to use the same token again (should fail - single use)
BetterAuthy::Services::PasswordlessService.verify_challenge(token: token)
# => {:success=>false, :error=>:already_used}
```

#### Testing Error Cases

```ruby
# Test with suspended user
suspended_user = User.create!(email: "suspended@example.com", suspended_at: Time.current)
BetterAuthy::Services::PasswordlessService.request_challenge(
  email: "suspended@example.com",
  delivery_method: "email"
)
# => {:success=>false, :error=>:suspended}

# Test with locked user
locked_user = User.create!(email: "locked@example.com", locked_at: Time.current)
BetterAuthy::Services::PasswordlessService.request_challenge(
  email: "locked@example.com",
  delivery_method: "email"
)
# => {:success=>false, :error=>:locked}

# Test expired token
user = User.create!(email: "expired@example.com")
result = BetterAuthy::Services::PasswordlessService.request_challenge(
  email: user.email,
  delivery_method: "email"
)
token = result[:token]

# Manually expire the challenge
result[:challenge].update!(expires_at: 1.hour.ago)

# Try to verify
BetterAuthy::Services::PasswordlessService.verify_challenge(token: token)
# => {:success=>false, :error=>:expired}
```

#### Testing One-Time Codes

```ruby
# Request a 6-digit code instead of magic link
result = BetterAuthy::Services::PasswordlessService.request_challenge(
  email: "code@example.com",
  delivery_method: "code"
)

code = result[:token]
# => "123456" (6 digits)

# Verify the code
BetterAuthy::Services::PasswordlessService.verify_challenge(token: code)
# => {:success=>true, :user=>#<User...>, :challenge=>#<UserPasswordlessChallenge...>}
```

#### Testing CleanupJob

```ruby
# Create some old challenges
user = User.create!(email: "cleanup@example.com")

# Create an expired challenge
expired = UserPasswordlessChallenge.create!(
  user: user,
  token_digest: "expired123",
  delivery_method: "email",
  expires_at: 2.hours.ago
)

# Create an old verified challenge
old_verified = UserPasswordlessChallenge.create!(
  user: user,
  token_digest: "oldverified123",
  delivery_method: "email",
  expires_at: 10.minutes.from_now,
  verified_at: 25.hours.ago
)

# Create a recent verified challenge (should NOT be deleted)
recent = UserPasswordlessChallenge.create!(
  user: user,
  token_digest: "recent123",
  delivery_method: "email",
  expires_at: 10.minutes.from_now,
  verified_at: 1.hour.ago
)

# Check counts before cleanup
UserPasswordlessChallenge.count
# => 3

# Run cleanup job
result = BetterAuthy::CleanupPasswordlessChallengesJob.new.perform
# => {:expired_count=>1, :verified_count=>1, :total_count=>2}

# Verify counts after cleanup
UserPasswordlessChallenge.count
# => 1 (only recent challenge remains)

UserPasswordlessChallenge.last.id == recent.id
# => true
```

#### Testing Models and Associations

```ruby
# Test user associations
user = User.create!(email: "assoc@example.com")
challenge = user.user_passwordless_challenges.create!(
  token_digest: "test123",
  delivery_method: "email",
  expires_at: 15.minutes.from_now
)

user.user_passwordless_challenges.count
# => 1

# Test challenge scopes
UserPasswordlessChallenge.expired.count
UserPasswordlessChallenge.verified.count
UserPasswordlessChallenge.unverified.count

# Test model methods
challenge.expired?
# => false

challenge.verified?
# => false

challenge.update!(verified_at: Time.current)
challenge.verified?
# => true
```

#### Resetting Test Data

```bash
# In Rails console
User.delete_all
UserPasswordlessChallenge.delete_all

# Or reset the entire database
exit
$ bin/rails db:reset
$ bin/rails console
```

#### Inspecting Database Directly

```bash
# Connect to PostgreSQL
$ psql dummy_development

# View users table
dummy_development=# SELECT * FROM users;

# View challenges with user email
dummy_development=# SELECT c.id, u.email, c.delivery_method, c.verified_at, c.expires_at
                     FROM user_passwordless_challenges c
                     JOIN users u ON c.user_id = u.id;

# Count challenges by status
dummy_development=# SELECT
  COUNT(CASE WHEN verified_at IS NOT NULL THEN 1 END) as verified,
  COUNT(CASE WHEN verified_at IS NULL AND expires_at > NOW() THEN 1 END) as pending,
  COUNT(CASE WHEN expires_at < NOW() THEN 1 END) as expired
FROM user_passwordless_challenges;
```

## Project Status

BetterAuthy is under active development following a phased implementation approach:

- ✅ **Phase 01**: Model Name Customization System (Complete)
- ✅ **Phase 02**: Base Generators & Migrations (Complete)
- ✅ **Phase 03**: Database Schema Optimization (Complete)
- ✅ **Phase 04**: Passwordless Authentication Core (Complete)
- ✅ **Phase 05**: Session Management & Security (Complete)
- ✅ **Phase 06**: Token Hashing & Encryption (Complete)
- ⏳ **Phase 07+**: Additional features (Pending)

See [docs/00_INDEX.md](docs/00_INDEX.md) for the complete implementation roadmap.

## Architecture

BetterAuthy is built as a Rails Engine gem with:

- **Configuration System**: Flexible model naming via `BetterAuthy.configuration`
- **Generators**: Rails generators for installation and setup
- **Models**: Active Record models with concerns
- **Controllers**: Mountable authentication endpoints
- **Views**: Customizable authentication UI

## Documentation

- [Implementation Roadmap](docs/00_INDEX.md)
- [TDD Guidelines](docs/TDD_GUIDELINES.md)
- [Phase 01: Model Customization](docs/01_model_name_customization.md)
- [Phase 02: Base Generators](docs/02_base_generators.md)
- [Phase 03: Database Schema](docs/03_database_core_tables.md)
- [Phase 04: Passwordless Authentication](docs/04_passwordless_email.md)
- [Phase 05: Session Management](docs/05_session_management.md)
- [Phase 06: Token Hashing & Encryption](docs/06_token_hashing.md)

## Contributing

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/amazing-feature`)
3. Follow TDD practices (see [TDD_GUIDELINES.md](docs/TDD_GUIDELINES.md))
4. Ensure all tests pass
5. Commit your changes (`git commit -m 'Add amazing feature'`)
6. Push to the branch (`git push origin feature/amazing-feature`)
7. Open a Pull Request

## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).

## Support

- [Issue Tracker](https://github.com/alessiobussolari/better_authy/issues)
- [Discussions](https://github.com/alessiobussolari/better_authy/discussions)
