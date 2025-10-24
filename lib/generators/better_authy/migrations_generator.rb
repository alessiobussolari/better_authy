# frozen_string_literal: true

require "rails/generators/base"
require "rails/generators/active_record"

module BetterAuthy
  module Generators
    # Generator for creating BetterAuthy database migrations
    #
    # This generator creates all necessary database migrations for BetterAuthy's
    # core functionality, including users, passwordless authentication, OTP,
    # device fingerprinting, and rate limiting.
    #
    # IMPORTANT: Run the install generator first to create the initializer,
    # as this generator reads configuration from it.
    #
    # Creates 6 migration files:
    # - Users table (or custom model name)
    # - Passwordless challenges
    # - OTP settings
    # - OTP recovery codes
    # - Device fingerprints
    # - Rate limit logs
    #
    # @example Generate migrations after installation
    #   rails generate better_authy:install
    #   rails generate better_authy:migrations
    #   rails db:migrate
    #
    # @raise [RuntimeError] if initializer doesn't exist
    # @see InstallGenerator
    # @since 0.1.0
    class MigrationsGenerator < Rails::Generators::Base
      include Rails::Generators::Migration
      source_root File.expand_path("templates/migrations", __dir__)

      # Verifies that the install generator has been run
      #
      # Checks for the existence of config/initializers/better_authy.rb
      # and raises an error if not found.
      #
      # @return [void]
      # @raise [RuntimeError] if initializer doesn't exist
      def check_configuration
        initializer_path = File.join(destination_root, "config/initializers/better_authy.rb")
        unless File.exist?(initializer_path)
          raise "Run 'rails g better_authy:install' first"
        end
      end

      # Creates the users table migration
      #
      # @return [void]
      def create_users_migration
        migration_template "create_users.rb.tt",
                          "db/migrate/create_#{user_table_name}.rb"
      end

      # Creates the passwordless challenges table migration
      #
      # @return [void]
      def create_passwordless_challenges_migration
        migration_template "create_passwordless_challenges.rb.tt",
                          "db/migrate/create_#{passwordless_challenge_table_name}.rb"
      end

      # Creates the OTP settings table migration
      #
      # @return [void]
      def create_otp_settings_migration
        migration_template "create_otp_settings.rb.tt",
                          "db/migrate/create_#{otp_setting_table_name}.rb"
      end

      # Creates the OTP recovery codes table migration
      #
      # @return [void]
      def create_otp_recovery_codes_migration
        migration_template "create_otp_recovery_codes.rb.tt",
                          "db/migrate/create_#{otp_recovery_code_table_name}.rb"
      end

      # Creates the device fingerprints table migration
      #
      # @return [void]
      def create_device_fingerprints_migration
        migration_template "create_device_fingerprints.rb.tt",
                          "db/migrate/create_#{device_fingerprint_table_name}.rb"
      end

      # Creates the rate limit logs table migration
      #
      # @return [void]
      def create_rate_limit_logs_migration
        migration_template "create_rate_limit_logs.rb.tt",
                          "db/migrate/create_#{rate_limit_log_table_name}.rb"
      end

      # Generates sequential migration timestamps
      #
      # Required by Rails::Generators::Migration to create unique
      # migration numbers for each migration file.
      #
      # @param dirname [String] the migrations directory
      # @return [String] the next migration number
      def self.next_migration_number(dirname)
        ActiveRecord::Generators::Base.next_migration_number(dirname)
      end

      private

      # @!group Configuration Accessors
      #
      # These methods delegate to BetterAuthy.configuration to get
      # the configured model names and table names for use in templates.

      # @return [String] the configured user class name
      # @api private
      def user_class_name
        BetterAuthy.configuration.user_class_name
      end

      # @return [String] the configured user table name
      # @api private
      def user_table_name
        BetterAuthy.configuration.user_table_name
      end

      # @return [String] the configured user foreign key
      # @api private
      def user_foreign_key
        BetterAuthy.configuration.user_foreign_key
      end

      # @return [String] the configured passwordless challenge class name
      # @api private
      def passwordless_challenge_class_name
        BetterAuthy.configuration.passwordless_challenge_class_name
      end

      # @return [String] the configured passwordless challenge table name
      # @api private
      def passwordless_challenge_table_name
        BetterAuthy.configuration.passwordless_challenge_table_name
      end

      # @return [String] the configured OTP setting class name
      # @api private
      def otp_setting_class_name
        BetterAuthy.configuration.otp_setting_class_name
      end

      # @return [String] the configured OTP setting table name
      # @api private
      def otp_setting_table_name
        BetterAuthy.configuration.otp_setting_table_name
      end

      # @return [String] the configured OTP recovery code class name
      # @api private
      def otp_recovery_code_class_name
        BetterAuthy.configuration.otp_recovery_code_class_name
      end

      # @return [String] the configured OTP recovery code table name
      # @api private
      def otp_recovery_code_table_name
        BetterAuthy.configuration.otp_recovery_code_table_name
      end

      # @return [String] the configured device fingerprint class name
      # @api private
      def device_fingerprint_class_name
        BetterAuthy.configuration.device_fingerprint_class_name
      end

      # @return [String] the configured device fingerprint table name
      # @api private
      def device_fingerprint_table_name
        BetterAuthy.configuration.device_fingerprint_table_name
      end

      # @return [String] the configured rate limit log class name
      # @api private
      def rate_limit_log_class_name
        BetterAuthy.configuration.rate_limit_log_class_name
      end

      # @return [String] the configured rate limit log table name
      # @api private
      def rate_limit_log_table_name
        BetterAuthy.configuration.rate_limit_log_table_name
      end

      # Returns the current Active Record migration version
      #
      # Used in migration templates to specify the Rails version.
      #
      # @return [String] migration version in format "[7.2]"
      # @api private
      def migration_version
        "[#{ActiveRecord::Migration.current_version}]"
      end

      # @!endgroup
    end
  end
end
