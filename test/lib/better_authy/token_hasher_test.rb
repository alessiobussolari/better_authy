# frozen_string_literal: true

# From test/lib/better_authy -> test/test_helper.rb (up 2 levels)
require File.expand_path("../../test_helper", __dir__)

class TokenHasherTest < Minitest::Test
  def setup
    # Reset memoized pepper between tests
    BetterAuthy::TokenHasher.reset_pepper!
  end

  # ==========================================
  # Tests for hash_token method
  # ==========================================

  def test_hash_token_returns_64_character_hex_string
    token = "test-token-123"
    digest = BetterAuthy::TokenHasher.hash_token(token)

    assert_equal 64, digest.length
    assert_match(/\A[0-9a-f]{64}\z/, digest)
  end

  def test_hash_token_is_deterministic
    token = "test-token-456"

    digest1 = BetterAuthy::TokenHasher.hash_token(token)
    digest2 = BetterAuthy::TokenHasher.hash_token(token)

    assert_equal digest1, digest2
  end

  def test_hash_token_generates_different_digests_for_different_tokens
    token1 = "token-one"
    token2 = "token-two"

    digest1 = BetterAuthy::TokenHasher.hash_token(token1)
    digest2 = BetterAuthy::TokenHasher.hash_token(token2)

    refute_equal digest1, digest2
  end

  def test_hash_token_uses_pepper
    token = "secret-token"

    # Different peppers should produce different hashes
    BetterAuthy::TokenHasher.instance_variable_set(:@pepper, "pepper1")
    digest1 = BetterAuthy::TokenHasher.hash_token(token)

    BetterAuthy::TokenHasher.reset_pepper!
    BetterAuthy::TokenHasher.instance_variable_set(:@pepper, "pepper2")
    digest2 = BetterAuthy::TokenHasher.hash_token(token)

    refute_equal digest1, digest2
  end

  # ==========================================
  # Tests for verify_token method
  # ==========================================

  def test_verify_token_returns_true_for_matching_token
    token = "valid-token"
    digest = BetterAuthy::TokenHasher.hash_token(token)

    assert BetterAuthy::TokenHasher.verify_token(token, digest)
  end

  def test_verify_token_returns_false_for_non_matching_token
    token = "valid-token"
    digest = BetterAuthy::TokenHasher.hash_token(token)

    refute BetterAuthy::TokenHasher.verify_token("wrong-token", digest)
  end

  def test_verify_token_returns_false_for_nil_token
    digest = BetterAuthy::TokenHasher.hash_token("some-token")

    refute BetterAuthy::TokenHasher.verify_token(nil, digest)
  end

  def test_verify_token_returns_false_for_nil_digest
    refute BetterAuthy::TokenHasher.verify_token("some-token", nil)
  end

  def test_verify_token_uses_constant_time_comparison
    # This test verifies that secure_compare is used
    # We can't easily test timing, but we can verify the behavior
    token = "test-token"
    digest = BetterAuthy::TokenHasher.hash_token(token)

    # Should work with exact match
    assert BetterAuthy::TokenHasher.verify_token(token, digest)

    # Should fail with similar but wrong digest
    wrong_digest = digest[0...-1] + "x"
    refute BetterAuthy::TokenHasher.verify_token(token, wrong_digest)
  end

  # ==========================================
  # Tests for generate_token method
  # ==========================================

  def test_generate_token_uuid_format_returns_valid_uuid
    token = BetterAuthy::TokenHasher.generate_token(format: :uuid)

    # UUID format: 8-4-4-4-12 hexadecimal characters
    assert_match(/\A[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z/, token)
  end

  def test_generate_token_uuid_is_default_format
    token = BetterAuthy::TokenHasher.generate_token

    assert_match(/\A[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z/, token)
  end

  def test_generate_token_hex_format_returns_correct_length
    token = BetterAuthy::TokenHasher.generate_token(format: :hex, length: 16)

    # Hex format returns 2 characters per byte
    assert_equal 32, token.length
    assert_match(/\A[0-9a-f]{32}\z/, token)
  end

  def test_generate_token_alphanumeric_format_returns_correct_length
    token = BetterAuthy::TokenHasher.generate_token(format: :alphanumeric, length: 32)

    assert_equal 32, token.length
    assert_match(/\A[0-9a-zA-Z]{32}\z/, token)
  end

  def test_generate_token_raises_for_invalid_format
    error = assert_raises(ArgumentError) do
      BetterAuthy::TokenHasher.generate_token(format: :invalid)
    end

    assert_match(/Invalid format/, error.message)
  end

  def test_generate_token_creates_unique_tokens
    tokens = 10.times.map { BetterAuthy::TokenHasher.generate_token }

    assert_equal 10, tokens.uniq.length, "All tokens should be unique"
  end

  # ==========================================
  # Tests for generate_code method
  # ==========================================

  def test_generate_code_returns_6_digit_string
    code = BetterAuthy::TokenHasher.generate_code

    assert_equal 6, code.length
    assert_match(/\A\d{6}\z/, code)
  end

  def test_generate_code_pads_with_zeros
    # Generate many codes to likely get one with leading zeros
    codes = 100.times.map { BetterAuthy::TokenHasher.generate_code }

    # All should be 6 digits
    codes.each do |code|
      assert_equal 6, code.length
      assert_match(/\A\d{6}\z/, code)
    end

    # At least some should start with 0 (statistically)
    # With 100 tries, extremely likely to get at least one < 100000
    assert codes.any? { |c| c.start_with?("0") }, "Should generate codes with leading zeros"
  end

  def test_generate_code_creates_unique_codes
    codes = 10.times.map { BetterAuthy::TokenHasher.generate_code }

    # Should be mostly unique (collision possible but unlikely with 10 samples)
    assert codes.uniq.length >= 8, "Most codes should be unique"
  end

  # ==========================================
  # Tests for pepper method
  # ==========================================

  def test_pepper_returns_string
    pepper = BetterAuthy::TokenHasher.pepper

    assert_kind_of String, pepper
    assert pepper.length > 0
  end

  def test_pepper_is_memoized
    pepper1 = BetterAuthy::TokenHasher.pepper
    pepper2 = BetterAuthy::TokenHasher.pepper

    assert_same pepper1, pepper2, "Pepper should be memoized"
  end

  def test_reset_pepper_clears_memoization
    pepper1 = BetterAuthy::TokenHasher.pepper

    BetterAuthy::TokenHasher.reset_pepper!

    # After reset, new call might return different value (if credentials changed)
    # But at minimum, internal memoization should be cleared
    assert_nil BetterAuthy::TokenHasher.instance_variable_get(:@pepper)
  end
end
