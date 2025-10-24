# frozen_string_literal: true

require "test_helper"
require "generators/better_authy/migrations_generator"
require "rails/generators/test_case"

class BetterAuthy::Generators::MigrationsGeneratorTest < Rails::Generators::TestCase
  tests BetterAuthy::Generators::MigrationsGenerator
  destination File.expand_path("../../../tmp", __dir__)
  setup :prepare_destination
  setup :create_initializer
  teardown :reset_configuration

  def create_initializer
    FileUtils.mkdir_p("#{destination_root}/config/initializers")
    File.write(
      "#{destination_root}/config/initializers/better_authy.rb",
      "BetterAuthy.configure { |c| c.user_class_name = 'User' }"
    )
  end

  def reset_configuration
    BetterAuthy.reset_configuration!
  end

  def reload_configuration_for_test(user_class_name)
    File.write(
      "#{destination_root}/config/initializers/better_authy.rb",
      "BetterAuthy.configure { |c| c.user_class_name = '#{user_class_name}' }"
    )
    # Reload the configuration by loading the initializer
    load "#{destination_root}/config/initializers/better_authy.rb"
  end

  def test_generator_creates_six_migration_files
    run_generator

    assert_migration "db/migrate/create_users.rb"
    assert_migration "db/migrate/create_user_passwordless_challenges.rb"
    assert_migration "db/migrate/create_user_otp_settings.rb"
    assert_migration "db/migrate/create_user_otp_recovery_codes.rb"
    assert_migration "db/migrate/create_user_device_fingerprints.rb"
    assert_migration "db/migrate/create_user_rate_limit_logs.rb"
  end

  def test_generator_fails_without_initializer
    FileUtils.rm_f("#{destination_root}/config/initializers/better_authy.rb")

    assert_raises RuntimeError do
      run_generator
    end
  end

  def test_users_migration_with_default_model
    run_generator

    assert_migration "db/migrate/create_users.rb" do |content|
      assert_match(/class CreateUsers < ActiveRecord::Migration/, content)
      assert_match(/create_table :users do/, content)
      assert_match(/t\.string :email, null: false/, content)
      assert_match(/t\.datetime :email_verified_at/, content)
      assert_match(/t\.datetime :last_sign_in_at/, content)
      assert_match(/t\.string :last_sign_in_ip/, content)
      assert_match(/t\.integer :sign_in_count, default: 0/, content)
      assert_match(/t\.datetime :suspended_at/, content)
      assert_match(/t\.datetime :locked_at/, content)
      assert_match(/add_index :users, :email, unique: true/, content)
    end
  end

  def test_passwordless_challenges_migration_with_default_model
    run_generator

    assert_migration "db/migrate/create_user_passwordless_challenges.rb" do |content|
      assert_match(/class CreateUserPasswordlessChallenges < ActiveRecord::Migration/, content)
      assert_match(/create_table :user_passwordless_challenges do/, content)
      assert_match(/t\.references :user, null: false, foreign_key: \{ to_table: :users \}/, content)
      assert_match(/t\.string :token_digest, null: false/, content)
      assert_match(/t\.string :delivery_method, null: false/, content)
      assert_match(/t\.datetime :expires_at, null: false/, content)
      assert_match(/t\.datetime :verified_at/, content)
      assert_match(/t\.string :request_ip/, content)
      assert_match(/t\.string :request_user_agent/, content)
      assert_match(/add_index :user_passwordless_challenges, :token_digest, unique: true/, content)
      assert_match(/add_index :user_passwordless_challenges, :expires_at/, content)
    end
  end

  def test_otp_settings_migration
    run_generator

    assert_migration "db/migrate/create_user_otp_settings.rb" do |content|
      assert_match(/create_table :user_otp_settings do/, content)
      assert_match(/t\.references :user, null: false, foreign_key: \{ to_table: :users \}, index: \{ unique: true \}/, content)
      assert_match(/t\.string :encrypted_secret/, content)
      assert_match(/t\.string :encrypted_secret_iv/, content)
      assert_match(/t\.string :otp_type, null: false, default: 'totp', limit: 10/, content)
      assert_match(/t\.integer :counter, default: 0/, content)
      assert_match(/t\.datetime :enabled_at/, content)
      assert_match(/t\.datetime :last_used_at/, content)
      assert_match(/t\.integer :backup_codes_count, default: 10/, content)
    end
  end

  def test_otp_recovery_codes_migration
    run_generator

    assert_migration "db/migrate/create_user_otp_recovery_codes.rb" do |content|
      assert_match(/create_table :user_otp_recovery_codes do/, content)
      assert_match(/t\.references :user, null: false, foreign_key: \{ to_table: :users \}/, content)
      assert_match(/t\.string :code_digest, null: false/, content)
      assert_match(/t\.datetime :used_at/, content)
      assert_match(/add_index :user_otp_recovery_codes, :code_digest/, content)
    end
  end

  def test_device_fingerprints_migration
    run_generator

    assert_migration "db/migrate/create_user_device_fingerprints.rb" do |content|
      assert_match(/create_table :user_device_fingerprints do/, content)
      assert_match(/t\.references :user, null: false, foreign_key: \{ to_table: :users \}/, content)
      assert_match(/t\.string :fingerprint_hash, null: false/, content)
      assert_match(/t\.string :remember_token_digest/, content)
      assert_match(/t\.datetime :remember_expires_at/, content)
      assert_match(/t\.datetime :last_used_at/, content)
      assert_match(/t\.string :request_user_agent/, content)
      assert_match(/t\.string :request_ip/, content)
      assert_match(/add_index :user_device_fingerprints, :fingerprint_hash/, content)
      assert_match(/add_index :user_device_fingerprints, :remember_token_digest/, content)
    end
  end

  def test_rate_limit_logs_migration
    run_generator

    assert_migration "db/migrate/create_user_rate_limit_logs.rb" do |content|
      assert_match(/create_table :user_rate_limit_logs do/, content)
      # NO foreign key - tracks anonymous users too
      assert_no_match(/t\.references :user/, content)
      assert_match(/t\.string :action, null: false, limit: 50/, content)
      assert_match(/t\.string :identifier, null: false, limit: 255/, content)
      assert_match(/t\.integer :attempts, default: 1, null: false/, content)
      assert_match(/t\.datetime :expires_at, null: false/, content)
      assert_match(/add_index :user_rate_limit_logs, \[:action, :identifier\], unique: true/, content)
      assert_match(/add_index :user_rate_limit_logs, :expires_at/, content)
    end
  end

  # Tests with custom Admin model
  def test_generates_all_migrations_with_admin_model
    reload_configuration_for_test('Admin')

    run_generator

    assert_migration "db/migrate/create_admins.rb"
    assert_migration "db/migrate/create_admin_passwordless_challenges.rb"
    assert_migration "db/migrate/create_admin_otp_settings.rb"
    assert_migration "db/migrate/create_admin_otp_recovery_codes.rb"
    assert_migration "db/migrate/create_admin_device_fingerprints.rb"
    assert_migration "db/migrate/create_admin_rate_limit_logs.rb"
  end

  def test_admin_table_uses_correct_naming
    reload_configuration_for_test('Admin')

    run_generator

    assert_migration "db/migrate/create_admins.rb" do |content|
      assert_match(/class CreateAdmins < ActiveRecord::Migration/, content)
      assert_match(/create_table :admins do/, content)
      assert_match(/add_index :admins, :email, unique: true/, content)
    end
  end

  def test_admin_passwordless_challenges_uses_admin_foreign_key
    reload_configuration_for_test('Admin')

    run_generator

    assert_migration "db/migrate/create_admin_passwordless_challenges.rb" do |content|
      assert_match(/class CreateAdminPasswordlessChallenges < ActiveRecord::Migration/, content)
      assert_match(/create_table :admin_passwordless_challenges do/, content)
      assert_match(/t\.references :admin, null: false, foreign_key: \{ to_table: :admins \}/, content)
    end
  end

  def test_admin_otp_settings_uses_admin_foreign_key_with_unique_index
    reload_configuration_for_test('Admin')

    run_generator

    assert_migration "db/migrate/create_admin_otp_settings.rb" do |content|
      assert_match(/create_table :admin_otp_settings do/, content)
      assert_match(/t\.references :admin, null: false, foreign_key: \{ to_table: :admins \}, index: \{ unique: true \}/, content)
    end
  end

  def test_account_model_uses_correct_naming
    reload_configuration_for_test('Account')

    run_generator

    assert_migration "db/migrate/create_accounts.rb" do |content|
      assert_match(/class CreateAccounts < ActiveRecord::Migration/, content)
      assert_match(/create_table :accounts do/, content)
    end

    assert_migration "db/migrate/create_account_device_fingerprints.rb" do |content|
      assert_match(/create_table :account_device_fingerprints do/, content)
      assert_match(/t\.references :account, null: false, foreign_key: \{ to_table: :accounts \}/, content)
    end
  end
end
