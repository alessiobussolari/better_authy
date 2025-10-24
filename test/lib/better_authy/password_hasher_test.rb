# frozen_string_literal: true

# From test/lib/better_authy -> test/test_helper.rb (up 2 levels)
require File.expand_path("../../test_helper", __dir__)

class PasswordHasherTest < Minitest::Test
  # ==========================================
  # Tests for hash_secret method
  # ==========================================

  def test_hash_secret_returns_bcrypt_hash
    secret = "MySecret123"
    digest = BetterAuthy::PasswordHasher.hash_secret(secret)

    # bcrypt hashes start with $2a$ or $2b$
    assert digest.start_with?("$2"), "Should return a bcrypt hash"
    assert digest.length >= 60, "bcrypt hash should be at least 60 characters"
  end

  def test_hash_secret_creates_different_hashes_for_same_secret
    secret = "SameSecret"

    digest1 = BetterAuthy::PasswordHasher.hash_secret(secret)
    digest2 = BetterAuthy::PasswordHasher.hash_secret(secret)

    # bcrypt uses random salt, so hashes should differ
    refute_equal digest1, digest2, "bcrypt should use different salts"
  end

  def test_hash_secret_uses_configured_cost_factor
    secret = "test"
    digest = BetterAuthy::PasswordHasher.hash_secret(secret)

    # Extract cost from bcrypt hash (format: $2a$12$...)
    cost = digest.split("$")[2].to_i

    expected_cost = BetterAuthy::PasswordHasher.cost_factor
    assert_equal expected_cost, cost
  end

  # ==========================================
  # Tests for verify_secret method
  # ==========================================

  def test_verify_secret_returns_true_for_matching_secret
    secret = "CorrectSecret"
    digest = BetterAuthy::PasswordHasher.hash_secret(secret)

    assert BetterAuthy::PasswordHasher.verify_secret(secret, digest)
  end

  def test_verify_secret_returns_false_for_non_matching_secret
    secret = "CorrectSecret"
    digest = BetterAuthy::PasswordHasher.hash_secret(secret)

    refute BetterAuthy::PasswordHasher.verify_secret("WrongSecret", digest)
  end

  def test_verify_secret_returns_false_for_nil_secret
    digest = BetterAuthy::PasswordHasher.hash_secret("some-secret")

    refute BetterAuthy::PasswordHasher.verify_secret(nil, digest)
  end

  def test_verify_secret_returns_false_for_nil_digest
    refute BetterAuthy::PasswordHasher.verify_secret("some-secret", nil)
  end

  def test_verify_secret_returns_false_for_invalid_hash
    refute BetterAuthy::PasswordHasher.verify_secret("secret", "not-a-valid-bcrypt-hash")
  end

  def test_verify_secret_handles_bcrypt_errors_gracefully
    # Invalid hash format should not raise, just return false
    result = BetterAuthy::PasswordHasher.verify_secret("secret", "invalid")

    assert_equal false, result
  end

  # ==========================================
  # Tests for generate_recovery_code method
  # ==========================================

  def test_generate_recovery_code_returns_8_character_string
    code = BetterAuthy::PasswordHasher.generate_recovery_code

    assert_equal 8, code.length
  end

  def test_generate_recovery_code_returns_uppercase_alphanumeric
    code = BetterAuthy::PasswordHasher.generate_recovery_code

    assert_match(/\A[0-9A-Z]{8}\z/, code)
  end

  def test_generate_recovery_code_creates_unique_codes
    codes = 10.times.map { BetterAuthy::PasswordHasher.generate_recovery_code }

    assert_equal 10, codes.uniq.length, "All recovery codes should be unique"
  end

  def test_generate_recovery_code_has_no_lowercase_letters
    # Generate many codes to ensure no lowercase letters
    codes = 20.times.map { BetterAuthy::PasswordHasher.generate_recovery_code }

    codes.each do |code|
      refute_match(/[a-z]/, code, "Code should not contain lowercase letters")
    end
  end

  # ==========================================
  # Tests for cost_factor method
  # ==========================================

  def test_cost_factor_returns_integer
    cost = BetterAuthy::PasswordHasher.cost_factor

    assert_kind_of Integer, cost
  end

  def test_cost_factor_is_in_valid_range
    cost = BetterAuthy::PasswordHasher.cost_factor

    # bcrypt cost must be between 4 and 31
    assert cost >= 4, "Cost factor too low"
    assert cost <= 31, "Cost factor too high"
  end

  def test_cost_factor_is_4_in_test_environment
    # When Rails.env is test, cost should be 4
    # In this test suite, Rails is not loaded, so cost will be 12 (production default)
    # We'll test by stubbing Rails
    skip "Rails.env not available in this test context"
  end

  # ==========================================
  # Integration test: full cycle
  # ==========================================

  def test_full_cycle_generate_hash_verify
    # Generate a recovery code
    code = BetterAuthy::PasswordHasher.generate_recovery_code

    # Hash it
    digest = BetterAuthy::PasswordHasher.hash_secret(code)

    # Verify the original code
    assert BetterAuthy::PasswordHasher.verify_secret(code, digest)

    # Verify wrong code fails
    wrong_code = BetterAuthy::PasswordHasher.generate_recovery_code
    refute BetterAuthy::PasswordHasher.verify_secret(wrong_code, digest)
  end
end
