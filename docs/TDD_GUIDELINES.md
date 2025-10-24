# Test-Driven Development (TDD) Guidelines for BetterAuthy

## TDD Philosophy

**ALL code in BetterAuthy MUST be developed using Test-Driven Development (TDD).**

### The Red-Green-Refactor Cycle

1. **RED**: Write a failing test first
2. **GREEN**: Write the minimum code to make it pass
3. **REFACTOR**: Improve the code while keeping tests green

### Why TDD?

- **Design First**: Tests force you to think about the API before implementation
- **Documentation**: Tests serve as executable documentation
- **Confidence**: Refactor with confidence knowing tests will catch regressions
- **Coverage**: 100% test coverage is automatic with TDD
- **Quality**: Better code design through testability

---

## TDD Workflow for Each Phase

### Step 1: Write the Test (RED)

```ruby
# test/services/passwordless_service_test.rb
class PasswordlessServiceTest < ActiveSupport::TestCase
  test "request_challenge creates a challenge for existing user" do
    user = users(:john)

    result = BetterAuthy::Services::PasswordlessService.request_challenge(
      email: user.email,
      delivery_method: 'email'
    )

    assert result[:success]
    assert_not_nil result[:challenge]
    assert_equal user, result[:user]
    assert_equal 1, user.passwordless_challenges.count
  end
end
```

**Run test**: `bundle exec rake test` → Should FAIL (code doesn't exist yet)

### Step 2: Implement (GREEN)

```ruby
# lib/better_authy/services/passwordless_service.rb
module BetterAuthy
  module Services
    class PasswordlessService
      def self.request_challenge(email:, delivery_method:)
        user = User.find_by(email: email)

        challenge = user.passwordless_challenges.create!(
          token_digest: generate_token_digest,
          delivery_method: delivery_method,
          expires_at: 15.minutes.from_now
        )

        { success: true, challenge: challenge, user: user }
      end

      private

      def self.generate_token_digest
        # Implementation
      end
    end
  end
end
```

**Run test**: `bundle exec rake test` → Should PASS

### Step 3: Refactor (REFACTOR)

Improve code quality, extract methods, add error handling, etc.

**Run tests after each change** to ensure nothing breaks.

---

## Test Structure

### Unit Tests

Test individual methods in isolation:

```ruby
# test/lib/better_authy/token_hasher_test.rb
class TokenHasherTest < ActiveSupport::TestCase
  test "hash_token returns SHA256 hex digest" do
    token = "test-token-123"
    digest = BetterAuthy::TokenHasher.hash_token(token)

    assert_equal 64, digest.length # SHA256 = 64 hex chars
    assert_match /\A[0-9a-f]{64}\z/, digest
  end
end
```

### Integration Tests

Test complete user flows:

```ruby
# test/integration/passwordless_authentication_test.rb
class PasswordlessAuthenticationTest < ActionDispatch::IntegrationTest
  test "user can sign in with magic link" do
    user = users(:john)

    # Request magic link
    post auth_passwordless_request_path, params: {
      email: user.email,
      delivery_method: 'email'
    }
    assert_response :success

    # Extract token from email (test helper)
    token = extract_token_from_last_email

    # Verify token
    get auth_passwordless_verify_path(token: token)
    assert_redirected_to root_path

    # User is signed in
    assert_equal user.id, session[:user_id]
  end
end
```

### Controller Tests

Test controller actions:

```ruby
# test/controllers/better_authy/passwordless_controller_test.rb
class PasswordlessControllerTest < ActionDispatch::IntegrationTest
  test "request_challenge returns success for valid email" do
    user = users(:john)

    post auth_passwordless_request_path, params: { email: user.email }

    assert_response :success
    json = JSON.parse(response.body)
    assert json['success']
  end
end
```

---

## Dummy Application Testing

### What is the Dummy App?

Located at `test/dummy/`, it's a minimal Rails 8.1 application used for testing the engine.

### Running Dummy App

```bash
# Start dummy app server
cd test/dummy
bundle exec rails server

# Run console
cd test/dummy
bundle exec rails console

# Run migrations
cd test/dummy
bundle exec rails db:migrate

# Check routes
cd test/dummy
bundle exec rails routes | grep better_authy
```

### Testing in Dummy App

The dummy app should:
1. Have all BetterAuthy migrations run
2. Include the BetterAuthy engine
3. Have a User model (or custom name)
4. Provide a real environment for integration tests

```ruby
# test/dummy/config/routes.rb
Rails.application.routes.draw do
  mount BetterAuthy::Engine => "/auth"

  root "home#index"
end
```

### Manual Testing Workflow

After implementing a feature:

1. **Run automated tests**: `bundle exec rake test`
2. **Start dummy app**: `cd test/dummy && rails s`
3. **Manual testing**: Visit `http://localhost:3000/auth/...`
4. **Check logs**: `tail -f test/dummy/log/development.log`
5. **Console testing**: `cd test/dummy && rails c`

---

## Test Coverage Requirements

### 100% Coverage Target

Every phase must achieve 100% test coverage before moving forward.

### Measuring Coverage

```bash
# Add to Gemfile
group :test do
  gem 'simplecov', require: false
end

# In test_helper.rb
require 'simplecov'
SimpleCov.start 'rails' do
  add_filter '/test/'
  add_filter '/config/'
  add_group 'Services', 'lib/better_authy/services'
  add_group 'Models', 'app/models'
  add_group 'Controllers', 'app/controllers'
end
```

### Coverage Report

```bash
bundle exec rake test
open coverage/index.html
```

---

## Test Organization

```
test/
├── test_helper.rb                    # Test configuration
├── fixtures/                         # Test data
│   ├── users.yml
│   ├── passwordless_challenges.yml
│   └── ...
├── lib/
│   └── better_authy/
│       ├── configuration_test.rb
│       ├── token_hasher_test.rb
│       ├── password_hasher_test.rb
│       └── services/
│           ├── passwordless_service_test.rb
│           ├── password_service_test.rb
│           └── ...
├── models/
│   ├── user_test.rb
│   ├── passwordless_challenge_test.rb
│   └── ...
├── controllers/
│   └── better_authy/
│       ├── passwordless_controller_test.rb
│       ├── sessions_controller_test.rb
│       └── ...
├── integration/
│   ├── passwordless_authentication_test.rb
│   ├── password_authentication_test.rb
│   └── ...
├── mailers/
│   └── better_authy/
│       └── passwordless_mailer_test.rb
├── jobs/
│   └── better_authy/
│       └── cleanup_passwordless_challenges_job_test.rb
├── generators/
│   ├── install_generator_test.rb
│   ├── migrations_generator_test.rb
│   └── ...
└── dummy/                            # Test Rails app
    ├── app/
    ├── config/
    ├── db/
    └── ...
```

---

## Common Test Patterns

### Testing Services

```ruby
class ServiceTest < ActiveSupport::TestCase
  setup do
    @user = users(:john)
  end

  test "service_method succeeds with valid input" do
    result = MyService.call(user: @user, param: 'value')

    assert result[:success]
    assert_not_nil result[:data]
  end

  test "service_method fails with invalid input" do
    result = MyService.call(user: @user, param: nil)

    assert_not result[:success]
    assert_equal :invalid_param, result[:error]
  end
end
```

### Testing Mailers

```ruby
class MailerTest < ActionMailer::TestCase
  test "magic_link email is sent" do
    user = users(:john)
    token = "test-token-123"

    email = BetterAuthy::PasswordlessMailer.magic_link(user, token)

    assert_emails 1 do
      email.deliver_now
    end

    assert_equal [user.email], email.to
    assert_match token, email.body.to_s
  end
end
```

### Testing Jobs

```ruby
class JobTest < ActiveJob::TestCase
  test "cleanup job deletes expired challenges" do
    expired = passwordless_challenges(:expired)
    active = passwordless_challenges(:active)

    assert_difference 'PasswordlessChallenge.count', -1 do
      CleanupPasswordlessChallengesJob.perform_now
    end

    assert_not PasswordlessChallenge.exists?(expired.id)
    assert PasswordlessChallenge.exists?(active.id)
  end
end
```

### Testing Generators

```ruby
class GeneratorTest < Rails::Generators::TestCase
  tests BetterAuthy::InstallGenerator
  destination Rails.root.join('tmp/generators')
  setup :prepare_destination

  test "generator creates initializer" do
    run_generator

    assert_file "config/initializers/better_authy.rb" do |content|
      assert_match /BetterAuthy.configure/, content
      assert_match /user_class_name/, content
    end
  end
end
```

---

## Fixtures Best Practices

```yaml
# test/fixtures/users.yml
john:
  email: john@example.com
  email_verified_at: <%= 1.day.ago %>
  last_sign_in_at: <%= 2.hours.ago %>
  sign_in_count: 5

jane:
  email: jane@example.com
  suspended_at: <%= 1.day.ago %>

locked:
  email: locked@example.com
  locked_at: <%= 1.hour.ago %>
```

---

## TDD Checklist for Each Phase

Before considering a phase complete:

- [ ] All features have tests written FIRST
- [ ] Tests follow Red-Green-Refactor cycle
- [ ] 100% code coverage achieved
- [ ] Unit tests cover all service methods
- [ ] Integration tests cover all user flows
- [ ] Controller tests cover all actions
- [ ] Edge cases are tested
- [ ] Error handling is tested
- [ ] Manual testing in dummy app completed
- [ ] All tests pass: `bundle exec rake test`

---

## Running Tests

```bash
# Run all tests
bundle exec rake test

# Run specific test file
bundle exec rake test TEST=test/services/passwordless_service_test.rb

# Run specific test case
bundle exec rake test TEST=test/services/passwordless_service_test.rb TESTOPTS="--name=test_request_challenge"

# Run with coverage
COVERAGE=true bundle exec rake test

# Run tests in parallel (faster)
bundle exec rake test PARALLEL_WORKERS=4
```

---

## CI/CD Integration

```yaml
# .github/workflows/test.yml
name: Tests

on: [push, pull_request]

jobs:
  test:
    runs-on: ubuntu-latest

    steps:
      - uses: actions/checkout@v3

      - name: Setup Ruby
        uses: ruby/setup-ruby@v1
        with:
          ruby-version: 3.2
          bundler-cache: true

      - name: Setup database
        run: |
          cd test/dummy
          bundle exec rails db:create db:migrate

      - name: Run tests
        run: bundle exec rake test

      - name: Upload coverage
        uses: codecov/codecov-action@v3
        with:
          files: ./coverage/.resultset.json
```

---

## Remember: TDD is NOT Optional

**Every single line of production code MUST have a test written FIRST.**

If you find yourself writing implementation code before tests, STOP and write the test first.

TDD is a discipline that leads to better design, fewer bugs, and more maintainable code.

---

**Last Updated**: 2025-10-24
**Rails Version**: 8.1+
**Testing Framework**: Minitest (Rails default)
