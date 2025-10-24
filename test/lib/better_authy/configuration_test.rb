# frozen_string_literal: true

require "test_helper"

class BetterAuthy::ConfigurationTest < Minitest::Test
  def setup
    @config = BetterAuthy::Configuration.new
  end

  # Test default values
  def test_has_default_user_class_name
    assert_equal "User", @config.user_class_name
  end

  def test_has_default_organization_class_name
    assert_equal "Organization", @config.organization_class_name
  end

  # Test user table name generation
  def test_user_table_name_returns_pluralized_table_name
    assert_equal "users", @config.user_table_name
  end

  def test_user_table_name_with_custom_name
    @config.user_class_name = "Admin"
    assert_equal "admins", @config.user_table_name
  end

  # Test user foreign key generation
  def test_user_foreign_key_returns_correct_key
    assert_equal "user_id", @config.user_foreign_key
  end

  def test_user_foreign_key_with_custom_name
    @config.user_class_name = "Admin"
    assert_equal "admin_id", @config.user_foreign_key
  end

  # Test derived model names
  def test_passwordless_challenge_class_name_derives_from_user
    assert_equal "UserPasswordlessChallenge", @config.passwordless_challenge_class_name
  end

  def test_passwordless_challenge_class_name_with_custom_user
    @config.user_class_name = "Admin"
    assert_equal "AdminPasswordlessChallenge", @config.passwordless_challenge_class_name
  end

  def test_passwordless_challenge_table_name
    assert_equal "user_passwordless_challenges", @config.passwordless_challenge_table_name
  end

  def test_passwordless_challenge_table_name_with_custom_user
    @config.user_class_name = "Admin"
    assert_equal "admin_passwordless_challenges", @config.passwordless_challenge_table_name
  end

  # Test OTP model names
  def test_otp_setting_class_name
    assert_equal "UserOtpSetting", @config.otp_setting_class_name
  end

  def test_otp_setting_class_name_with_custom_user
    @config.user_class_name = "Admin"
    assert_equal "AdminOtpSetting", @config.otp_setting_class_name
  end

  # Test device fingerprint names
  def test_device_fingerprint_class_name
    assert_equal "UserDeviceFingerprint", @config.device_fingerprint_class_name
  end

  def test_device_fingerprint_class_name_with_custom_user
    @config.user_class_name = "Account"
    assert_equal "AccountDeviceFingerprint", @config.device_fingerprint_class_name
  end

  # Test organization model names
  def test_organization_table_name
    assert_equal "organizations", @config.organization_table_name
  end

  def test_organization_table_name_with_custom_name
    @config.organization_class_name = "Team"
    assert_equal "teams", @config.organization_table_name
  end

  def test_organization_member_class_name
    assert_equal "OrganizationMember", @config.organization_member_class_name
  end

  def test_organization_member_class_name_with_custom_org
    @config.organization_class_name = "Team"
    assert_equal "TeamMember", @config.organization_member_class_name
  end

  # Test rate limit log names
  def test_rate_limit_log_class_name
    assert_equal "UserRateLimitLog", @config.rate_limit_log_class_name
  end

  def test_rate_limit_log_class_name_with_custom_user
    @config.user_class_name = "Admin"
    assert_equal "AdminRateLimitLog", @config.rate_limit_log_class_name
  end
end
