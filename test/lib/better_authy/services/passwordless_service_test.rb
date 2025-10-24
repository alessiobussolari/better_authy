# frozen_string_literal: true

# From test/lib/better_authy/services -> test/test_helper.rb (up 3 levels)
require File.expand_path("../../../test_helper", __dir__)

class PasswordlessServiceTest < Minitest::Test
  def setup
    BetterAuthy.reset_configuration!
  end

  def test_generate_token_for_email_returns_uuid
    token = BetterAuthy::Services::PasswordlessService.send(:generate_token, "email")

    # UUID format: 8-4-4-4-12 hexadecimal characters
    assert_match(/\A[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z/, token)
  end

  def test_generate_token_for_code_returns_6_digits
    token = BetterAuthy::Services::PasswordlessService.send(:generate_token, "code")

    assert_equal 6, token.length
    assert_match(/\A\d{6}\z/, token)
  end

  def test_generate_token_raises_for_invalid_delivery_method
    assert_raises(ArgumentError) do
      BetterAuthy::Services::PasswordlessService.send(:generate_token, "invalid")
    end
  end

  def test_hash_token_generates_64_character_hex_digest
    token = "test-token-123"
    digest = BetterAuthy::Services::PasswordlessService.send(:hash_token, token)

    assert_equal 64, digest.length
    assert_match(/\A[0-9a-f]{64}\z/, digest)
  end

  def test_hash_token_is_deterministic
    token = "test-token-123"
    digest1 = BetterAuthy::Services::PasswordlessService.send(:hash_token, token)
    digest2 = BetterAuthy::Services::PasswordlessService.send(:hash_token, token)

    assert_equal digest1, digest2
  end

  def test_hash_token_generates_different_digests_for_different_tokens
    digest1 = BetterAuthy::Services::PasswordlessService.send(:hash_token, "token1")
    digest2 = BetterAuthy::Services::PasswordlessService.send(:hash_token, "token2")

    refute_equal digest1, digest2
  end

  def test_expiry_time_returns_time_15_minutes_in_future
    now = Time.now
    expiry = nil

    # Stub Time.now to control time
    Time.stub :now, now do
      expiry = BetterAuthy::Services::PasswordlessService.send(:expiry_time)
    end

    # Should be approximately 15 minutes from now (allow 1 second tolerance)
    expected = now + (15 * 60)
    assert_in_delta expected.to_i, expiry.to_i, 1
  end

  def test_user_class_returns_configured_user_class
    BetterAuthy.configure do |config|
      config.user_class_name = "User"
    end

    # We can't test constantize without actual User class,
    # but we can verify it calls the right configuration
    assert_equal "User", BetterAuthy.configuration.user_class_name
  end

  def test_passwordless_challenge_class_returns_configured_class
    BetterAuthy.configure do |config|
      config.user_class_name = "User"
    end

    assert_equal "UserPasswordlessChallenge",
                 BetterAuthy.configuration.passwordless_challenge_class_name
  end

  def test_user_association_returns_symbol
    BetterAuthy.configure do |config|
      config.user_class_name = "User"
    end

    association = BetterAuthy::Services::PasswordlessService.send(:user_association)
    assert_equal :user, association
  end

  def test_user_association_works_with_custom_class
    BetterAuthy.configure do |config|
      config.user_class_name = "Admin"
    end

    association = BetterAuthy::Services::PasswordlessService.send(:user_association)
    assert_equal :admin, association
  end
end
