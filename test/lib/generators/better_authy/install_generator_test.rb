# frozen_string_literal: true

require "test_helper"
require "generators/better_authy/install_generator"
require "rails/generators/test_case"

class BetterAuthy::Generators::InstallGeneratorTest < Rails::Generators::TestCase
  tests BetterAuthy::Generators::InstallGenerator
  destination File.expand_path("../../../tmp", __dir__)
  setup :prepare_destination

  def test_generator_creates_initializer_file
    run_generator

    assert_file "config/initializers/better_authy.rb"
  end

  def test_initializer_contains_configuration_block
    run_generator

    assert_file "config/initializers/better_authy.rb" do |content|
      assert_match(/BetterAuthy\.configure do \|config\|/, content)
    end
  end

  def test_initializer_contains_user_class_name_config
    run_generator

    assert_file "config/initializers/better_authy.rb" do |content|
      assert_match(/config\.user_class_name = "User"/, content)
    end
  end

  def test_initializer_contains_organization_class_name_config
    run_generator

    assert_file "config/initializers/better_authy.rb" do |content|
      assert_match(/config\.organization_class_name = "Organization"/, content)
    end
  end

  def test_initializer_contains_helpful_comments
    run_generator

    assert_file "config/initializers/better_authy.rb" do |content|
      assert_match(/# Configuration for BetterAuthy/, content)
    end
  end

  def test_generator_with_custom_user_class
    run_generator ["--user-class", "Admin"]

    assert_file "config/initializers/better_authy.rb" do |content|
      assert_match(/config\.user_class_name = "Admin"/, content)
    end
  end

  def test_generator_with_custom_organization_class
    run_generator ["--organization-class", "Team"]

    assert_file "config/initializers/better_authy.rb" do |content|
      assert_match(/config\.organization_class_name = "Team"/, content)
    end
  end

  def test_generator_with_both_custom_classes
    run_generator ["--user-class", "Account", "--organization-class", "Company"]

    assert_file "config/initializers/better_authy.rb" do |content|
      assert_match(/config\.user_class_name = "Account"/, content)
      assert_match(/config\.organization_class_name = "Company"/, content)
    end
  end
end
