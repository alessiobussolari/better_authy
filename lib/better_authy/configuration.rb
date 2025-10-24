# frozen_string_literal: true

module BetterAuthy
  # Configuration class for BetterAuthy
  #
  # This class manages all configurable aspects of BetterAuthy, including
  # custom model names and their derived associations. It automatically
  # handles table name generation and foreign key conventions following
  # Rails naming standards.
  #
  # All model names can be customized during installation to match your
  # application's domain model. For example, instead of "User", you might
  # use "Admin", "Account", or "Member".
  #
  # @example Basic usage
  #   config = BetterAuthy::Configuration.new
  #   config.user_class_name = "Admin"
  #   config.user_table_name # => "admins"
  #
  # @example In an initializer
  #   BetterAuthy.configure do |config|
  #     config.user_class_name = "Account"
  #     config.organization_class_name = "Workspace"
  #   end
  #
  # @see BetterAuthy.configure
  # @since 0.1.0
  class Configuration
    # @!attribute [rw] user_class_name
    #   The name of the primary user model class
    #   @return [String] defaults to "User"
    #
    # @!attribute [rw] organization_class_name
    #   The name of the organization/tenant model class
    #   @return [String] defaults to "Organization"
    attr_accessor :user_class_name, :organization_class_name

    # Initializes a new Configuration with default values
    #
    # @return [Configuration]
    def initialize
      @user_class_name = "User"
      @organization_class_name = "Organization"
    end

    # @!group User Model Helpers

    # Returns the pluralized, underscored table name for the user model
    #
    # Uses Rails' tableize method to convert class names to table names
    # following Rails conventions (e.g., "Admin" → "admins").
    #
    # @return [String] the table name
    #
    # @example With default User class
    #   config.user_table_name # => "users"
    #
    # @example With custom Admin class
    #   config.user_class_name = "Admin"
    #   config.user_table_name # => "admins"
    def user_table_name
      user_class_name.tableize
    end

    # Returns the foreign key column name for the user model
    #
    # Follows Rails naming conventions for foreign keys by underscoring
    # the class name and appending "_id".
    #
    # @return [String] the foreign key name
    #
    # @example With default User class
    #   config.user_foreign_key # => "user_id"
    #
    # @example With custom Admin class
    #   config.user_class_name = "Admin"
    #   config.user_foreign_key # => "admin_id"
    def user_foreign_key
      "#{user_class_name.underscore}_id"
    end

    # @!endgroup

    # @!group Derived Model Names

    # Returns the class name for passwordless challenge model
    #
    # Derives the model name by prefixing the user class name.
    # For "User" model, returns "UserPasswordlessChallenge".
    # For custom models like "Admin", returns "AdminPasswordlessChallenge".
    #
    # @return [String] the derived class name
    #
    # @example With User class
    #   config.passwordless_challenge_class_name # => "UserPasswordlessChallenge"
    #
    # @example With Admin class
    #   config.user_class_name = "Admin"
    #   config.passwordless_challenge_class_name # => "AdminPasswordlessChallenge"
    def passwordless_challenge_class_name
      derived_model_name("PasswordlessChallenge")
    end

    # Returns the table name for passwordless challenge model
    #
    # @return [String] the pluralized, underscored table name
    #
    # @example
    #   config.passwordless_challenge_table_name # => "user_passwordless_challenges"
    def passwordless_challenge_table_name
      passwordless_challenge_class_name.tableize
    end

    # Returns the class name for OTP settings model
    #
    # @return [String] the derived class name
    #
    # @example
    #   config.otp_setting_class_name # => "UserOtpSetting"
    def otp_setting_class_name
      derived_model_name("OtpSetting")
    end

    # Returns the table name for OTP settings model
    #
    # @return [String] the pluralized, underscored table name
    #
    # @example
    #   config.otp_setting_table_name # => "user_otp_settings"
    def otp_setting_table_name
      otp_setting_class_name.tableize
    end

    # Returns the class name for OTP recovery codes model
    #
    # @return [String] the derived class name
    #
    # @example
    #   config.otp_recovery_code_class_name # => "UserOtpRecoveryCode"
    def otp_recovery_code_class_name
      derived_model_name("OtpRecoveryCode")
    end

    # Returns the table name for OTP recovery codes model
    #
    # @return [String] the pluralized, underscored table name
    #
    # @example
    #   config.otp_recovery_code_table_name # => "user_otp_recovery_codes"
    def otp_recovery_code_table_name
      otp_recovery_code_class_name.tableize
    end

    # Returns the class name for device fingerprint model
    #
    # @return [String] the derived class name
    #
    # @example
    #   config.device_fingerprint_class_name # => "UserDeviceFingerprint"
    def device_fingerprint_class_name
      derived_model_name("DeviceFingerprint")
    end

    # Returns the table name for device fingerprint model
    #
    # @return [String] the pluralized, underscored table name
    #
    # @example
    #   config.device_fingerprint_table_name # => "user_device_fingerprints"
    def device_fingerprint_table_name
      device_fingerprint_class_name.tableize
    end

    # Returns the class name for session model
    #
    # @return [String] the derived class name
    #
    # @example
    #   config.session_class_name # => "UserSession"
    def session_class_name
      derived_model_name("Session")
    end

    # Returns the table name for session model
    #
    # @return [String] the pluralized, underscored table name
    #
    # @example
    #   config.session_table_name # => "user_sessions"
    def session_table_name
      session_class_name.tableize
    end

    # Returns the class name for rate limit log model
    #
    # @return [String] the derived class name
    #
    # @example
    #   config.rate_limit_log_class_name # => "UserRateLimitLog"
    def rate_limit_log_class_name
      derived_model_name("RateLimitLog")
    end

    # Returns the table name for rate limit log model
    #
    # @return [String] the pluralized, underscored table name
    #
    # @example
    #   config.rate_limit_log_table_name # => "user_rate_limit_logs"
    def rate_limit_log_table_name
      rate_limit_log_class_name.tableize
    end

    # @!endgroup

    # @!group Organization Model Helpers

    # Returns the pluralized, underscored table name for the organization model
    #
    # @return [String] the table name
    #
    # @example With default Organization class
    #   config.organization_table_name # => "organizations"
    #
    # @example With custom Workspace class
    #   config.organization_class_name = "Workspace"
    #   config.organization_table_name # => "workspaces"
    def organization_table_name
      organization_class_name.tableize
    end

    # Returns the foreign key column name for the organization model
    #
    # @return [String] the foreign key name
    #
    # @example
    #   config.organization_foreign_key # => "organization_id"
    def organization_foreign_key
      "#{organization_class_name.underscore}_id"
    end

    # Returns the class name for organization member model
    #
    # @return [String] the derived class name
    #
    # @example
    #   config.organization_member_class_name # => "OrganizationMember"
    def organization_member_class_name
      "#{organization_class_name}Member"
    end

    # Returns the table name for organization member model
    #
    # @return [String] the pluralized, underscored table name
    #
    # @example
    #   config.organization_member_table_name # => "organization_members"
    def organization_member_table_name
      organization_member_class_name.tableize
    end

    # Returns the class name for organization invitation model
    #
    # @return [String] the derived class name
    #
    # @example
    #   config.organization_invitation_class_name # => "OrganizationInvitation"
    def organization_invitation_class_name
      "#{organization_class_name}Invitation"
    end

    # Returns the table name for organization invitation model
    #
    # @return [String] the pluralized, underscored table name
    #
    # @example
    #   config.organization_invitation_table_name # => "organization_invitations"
    def organization_invitation_table_name
      organization_invitation_class_name.tableize
    end

    # @!endgroup

    private

    # Derives a model name by prefixing with the user class name
    #
    # This is the core naming strategy for all user-related models in BetterAuthy.
    # It ensures consistency across all authentication-related models.
    #
    # @param base_name [String] the base model name (e.g., "PasswordlessChallenge")
    # @return [String] the derived class name
    #
    # @example
    #   derived_model_name("Session") # => "UserSession" (if user_class_name is "User")
    #
    # @api private
    def derived_model_name(base_name)
      "#{user_class_name}#{base_name}"
    end
  end
end
