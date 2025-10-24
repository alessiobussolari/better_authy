# Phase 07: SMS Passwordless Authentication

**Priority**: MEDIUM - Optional Core Feature
**Estimated Time**: 3-4 days
**Dependencies**: Phase 04 (Passwordless Email)
**Rails Version**: 8.1+

## Overview

Add SMS-based passwordless authentication as an alternative to email. This phase implements a lambda/adapter pattern that allows users to bring their own SMS provider (Twilio, AWS SNS, Vonage, etc.) without forcing gem dependencies.

## Goals

1. Add SMS generator to add `sms_number` column to users table
2. Extend PasswordlessService to support SMS delivery
3. Generate 6-digit numeric codes for SMS (no UUID)
4. Implement lambda/adapter pattern for SMS providers
5. Add phone number validation and formatting
6. Document integration with major SMS providers

## Architecture

**Lambda Pattern**: Users provide a lambda/proc that handles SMS delivery:

```ruby
BetterAuthy.configure do |config|
  config.sms_delivery = lambda do |context|
    # context.user => User object
    # context.code => 6-digit code
    # context.phone_number => E.164 formatted number
    # context.request => Request object (IP, UA)

    # User calls their SMS provider here
    YourSmsService.send(to: context.phone_number, message: "Your code: #{context.code}")
  end
end
```

## Implementation Checklist

### 1. SMS Generator

Create `lib/generators/better_authy/add_sms_generator.rb`:

- [ ] Add migration to add `sms_number` column to users table
- [ ] Add `sms_verified_at` column
- [ ] Add index on `sms_number`

```ruby
module BetterAuthy
  module Generators
    class AddSmsGenerator < Rails::Generators::Base
      include Rails::Generators::Migration
      source_root File.expand_path("templates", __dir__)

      def self.next_migration_number(dirname)
        next_migration_number = current_migration_number(dirname) + 1
        Time.now.utc.strftime("%Y%m%d%H%M%S")
      end

      def create_migration
        migration_template "add_sms_to_users.rb.tt",
          "db/migrate/add_sms_to_#{user_table_name}.rb"
      end

      private

      def user_table_name
        BetterAuthy.configuration.user_table_name
      end
    end
  end
end
```

**Migration Template** (`add_sms_to_users.rb.tt`):

```ruby
class AddSmsTo<%= user_class_name.pluralize %> < ActiveRecord::Migration[8.1]
  def change
    add_column :<%= user_table_name %>, :sms_number, :string
    add_column :<%= user_table_name %>, :sms_verified_at, :datetime

    add_index :<%= user_table_name %>, :sms_number
  end
end
```

### 2. Phone Number Validation

Add to User model:

- [ ] Validate phone number format (E.164 preferred)
- [ ] Normalize phone numbers before save
- [ ] Optional: Use phonelib gem for robust validation

```ruby
# In User model (generated or updated):
validates :sms_number,
          format: { with: /\A\+?[1-9]\d{1,14}\z/, message: "must be a valid phone number" },
          uniqueness: { case_sensitive: false },
          allow_blank: true

before_save :normalize_sms_number

private

def normalize_sms_number
  return if sms_number.blank?

  # Remove spaces, dashes, parentheses
  self.sms_number = sms_number.gsub(/[\s\-\(\)]/, '')

  # Add + prefix if missing
  self.sms_number = "+#{sms_number}" unless sms_number.start_with?('+')
end
```

### 3. Extend PasswordlessService

Update `lib/better_authy/services/passwordless_service.rb`:

- [ ] Support `delivery_method: 'sms'`
- [ ] Generate 6-digit codes for SMS (not UUID)
- [ ] Call SMS lambda for delivery
- [ ] Handle SMS delivery errors

```ruby
def self.request_challenge(email: nil, sms_number: nil, delivery_method: 'email', request: nil)
  # Find user by email or SMS
  user = if delivery_method == 'sms'
    raise ArgumentError, "SMS not enabled" unless BetterAuthy.configuration.sms_enabled
    raise ArgumentError, "sms_number required for SMS delivery" if sms_number.blank?

    # Normalize phone number
    normalized_number = normalize_phone_number(sms_number)
    user_class.find_by(sms_number: normalized_number)
  else
    email = email.to_s.strip.downcase
    user_class.find_by(email: email)
  end

  return { success: false, error: :user_not_found } unless user
  return { success: false, error: :suspended } if user.suspended?
  return { success: false, error: :locked } if user.locked?

  # Rate limiting
  identifier = delivery_method == 'sms' ? normalized_number : email
  return { success: false, error: :rate_limited } if rate_limited?(identifier, request, delivery_method)

  # Generate token (6-digit for SMS, UUID for email)
  token = generate_token(delivery_method)
  token_digest = hash_token(token)

  # Create challenge
  challenge = user.passwordless_challenges.create!(
    token_digest: token_digest,
    delivery_method: delivery_method,
    expires_at: 15.minutes.from_now,
    request_ip: request&.remote_ip,
    request_user_agent: request&.user_agent
  )

  # Deliver
  if delivery_method == 'sms'
    deliver_sms(user, token, normalized_number, request)
  else
    deliver_email(user, token)
  end

  { success: true, user: user, challenge: challenge }
end

private

def self.generate_token(delivery_method)
  case delivery_method
  when 'sms'
    SecureRandom.random_number(1_000_000).to_s.rjust(6, '0')
  when 'email'
    SecureRandom.uuid
  else
    raise ArgumentError, "Invalid delivery method: #{delivery_method}"
  end
end

def self.normalize_phone_number(phone)
  phone = phone.to_s.gsub(/[\s\-\(\)]/, '')
  phone = "+#{phone}" unless phone.start_with?('+')
  phone
end

def self.deliver_sms(user, code, phone_number, request)
  sms_lambda = BetterAuthy.configuration.sms_delivery

  raise ConfigurationError, "SMS delivery lambda not configured" unless sms_lambda

  context = OpenStruct.new(
    user: user,
    code: code,
    phone_number: phone_number,
    request: request,
    expires_in: "15 minutes"
  )

  sms_lambda.call(context)
rescue => e
  Rails.logger.error("SMS delivery failed: #{e.message}")
  raise SmsDeliveryError, "Failed to send SMS: #{e.message}"
end
```

### 4. Configuration

Add to initializer:

```ruby
BetterAuthy.configure do |config|
  # SMS Settings
  config.sms_enabled = false  # Enable after configuring lambda
  config.sms_delivery = nil   # Lambda for SMS delivery

  # Example with Twilio:
  # config.sms_delivery = lambda do |context|
  #   client = Twilio::REST::Client.new(
  #     ENV['TWILIO_ACCOUNT_SID'],
  #     ENV['TWILIO_AUTH_TOKEN']
  #   )
  #
  #   client.messages.create(
  #     from: ENV['TWILIO_PHONE_NUMBER'],
  #     to: context.phone_number,
  #     body: "Your verification code is: #{context.code}. Valid for #{context.expires_in}."
  #   )
  # end
end
```

### 5. Controller Updates

Update `PasswordlessController`:

```ruby
def request_challenge
  if params[:delivery_method] == 'sms'
    result = PasswordlessService.request_challenge(
      sms_number: params[:sms_number],
      delivery_method: 'sms',
      request: request
    )
  else
    result = PasswordlessService.request_challenge(
      email: params[:email],
      delivery_method: 'email',
      request: request
    )
  end

  if result[:success]
    render json: {
      success: true,
      message: message_for_delivery_method(params[:delivery_method])
    }
  else
    render json: {
      success: false,
      error: error_message(result[:error])
    }, status: :unprocessable_entity
  end
end

private

def message_for_delivery_method(method)
  case method
  when 'sms'
    t('better_authy.messages.passwordless.sms_sent')
  else
    t('better_authy.messages.passwordless.email_sent')
  end
end
```

### 6. SMS Provider Examples Documentation

Create comprehensive examples for popular providers:

#### Twilio Example

```ruby
# Gemfile
gem 'twilio-ruby'

# config/initializers/better_authy.rb
config.sms_delivery = lambda do |context|
  client = Twilio::REST::Client.new(
    ENV['TWILIO_ACCOUNT_SID'],
    ENV['TWILIO_AUTH_TOKEN']
  )

  client.messages.create(
    from: ENV['TWILIO_PHONE_NUMBER'],
    to: context.phone_number,
    body: "Your #{Rails.application.class.module_parent_name} verification code is: #{context.code}. " \
          "Valid for #{context.expires_in}. Do not share this code."
  )
end
```

#### AWS SNS Example

```ruby
# Gemfile
gem 'aws-sdk-sns'

# config/initializers/better_authy.rb
config.sms_delivery = lambda do |context|
  sns = Aws::SNS::Client.new(
    region: ENV['AWS_REGION'],
    access_key_id: ENV['AWS_ACCESS_KEY_ID'],
    secret_access_key: ENV['AWS_SECRET_ACCESS_KEY']
  )

  sns.publish(
    phone_number: context.phone_number,
    message: "Your verification code: #{context.code}. Valid for #{context.expires_in}."
  )
end
```

#### Vonage (Nexmo) Example

```ruby
# Gemfile
gem 'vonage'

# config/initializers/better_authy.rb
config.sms_delivery = lambda do |context|
  client = Vonage::Client.new(
    api_key: ENV['VONAGE_API_KEY'],
    api_secret: ENV['VONAGE_API_SECRET']
  )

  client.sms.send(
    from: ENV['VONAGE_BRAND_NAME'],
    to: context.phone_number,
    text: "Your verification code: #{context.code}"
  )
end
```

### 7. Error Handling

Create custom exceptions:

```ruby
module BetterAuthy
  class SmsDeliveryError < StandardError; end
  class ConfigurationError < StandardError; end
end
```

### 8. Testing

#### Unit Tests

- [ ] Test SMS generator creates migration
- [ ] Test phone number validation (valid formats)
- [ ] Test phone number normalization
- [ ] Test SMS code generation (6 digits)
- [ ] Test SMS delivery lambda is called with correct context
- [ ] Test error handling when lambda not configured

#### Integration Tests

- [ ] Test full SMS authentication flow
  - [ ] User requests SMS code
  - [ ] Code is generated and "sent" (stubbed)
  - [ ] User enters code
  - [ ] User is signed in

- [ ] Test SMS rate limiting
- [ ] Test invalid phone numbers

#### Mock SMS Provider

```ruby
# In test_helper.rb or spec_helper.rb
BetterAuthy.configure do |config|
  config.sms_enabled = true
  config.sms_delivery = lambda do |context|
    # Store code for testing
    $last_sms_code = context.code
    $last_sms_phone = context.phone_number
  end
end

# In tests:
def last_sms_code
  $last_sms_code
end
```

## Acceptance Criteria

- [ ] `rails g better_authy:add_sms` creates migration for sms_number column
- [ ] Phone numbers are validated and normalized
- [ ] SMS codes are 6 digits (numeric only)
- [ ] Lambda pattern allows any SMS provider
- [ ] SMS delivery errors are handled gracefully
- [ ] Rate limiting works for SMS (separate from email)
- [ ] Documentation includes examples for 3+ SMS providers
- [ ] Tests cover SMS flow with mocked delivery
- [ ] All tests pass (100% coverage)

## Testing Commands

```bash
# Generate migration
rails g better_authy:add_sms
rails db:migrate

# Manual testing
rails console
> user = User.create!(email: 'test@example.com', sms_number: '+1234567890')
> result = BetterAuthy::Services::PasswordlessService.request_challenge(
    sms_number: '+1234567890',
    delivery_method: 'sms'
  )
> result[:success]  # => true
> last_sms_code  # => "123456" (in test mode)
> verify_result = BetterAuthy::Services::PasswordlessService.verify_challenge(
    token: '123456'
  )
> verify_result[:success]  # => true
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
1. Proceed to [Phase 08: Password Authentication (Hybrid)](./08_password_authentication.md)
2. Users can now authenticate via email OR SMS
3. Optional: Add SMS verification flow (verify phone before using)

## Notes

- **No gem dependencies**: Lambda pattern keeps the gem lightweight
- **Provider agnostic**: Works with any SMS provider
- **Cost consideration**: SMS costs money - implement rate limiting strictly
- **Phone verification**: Consider adding a verification step before allowing SMS auth
- **International support**: E.164 format supports international numbers
- **Testing**: Use mock lambda in tests to avoid SMS costs

## References

- features.md lines 5695-5899 (SMS Delivery Adapters)
- features.md lines 6355-6375 (Phase 4: SMS Passwordless)
