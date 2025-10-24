# frozen_string_literal: true

require "rails/generators/base"

module BetterAuthy
  module Generators
    # Generator for installing BetterAuthy into a Rails application
    #
    # This generator creates the initializer file with configuration
    # for custom model names. It's the first step in setting up BetterAuthy.
    #
    # After running this generator, review the created initializer file
    # and then run the migrations generator to create database tables.
    #
    # @example Default installation (User model)
    #   rails generate better_authy:install
    #
    # @example Custom user model
    #   rails generate better_authy:install --user-class=Admin
    #
    # @example Custom user and organization models
    #   rails generate better_authy:install --user-class=Account --organization-class=Workspace
    #
    # @see MigrationsGenerator
    # @since 0.1.0
    class InstallGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      # @!group Class Options

      # User model class name option
      class_option :user_class, type: :string, default: "User",
                   desc: "The name of your user model class (default: User)"

      # Organization model class name option
      class_option :organization_class, type: :string, default: "Organization",
                   desc: "The name of your organization model class (default: Organization)"

      # @!endgroup

      # Copies the BetterAuthy initializer template to the application
      #
      # Creates config/initializers/better_authy.rb with the configured
      # model names. This file should be reviewed before running migrations.
      #
      # @return [void]
      def copy_initializer
        template "better_authy.rb", "config/initializers/better_authy.rb"
      end

      private

      # Returns the configured user class name from options
      #
      # This value is used in the template to set the configuration.
      #
      # @return [String] the user class name from options
      # @api private
      def user_class_name
        options[:user_class]
      end

      # Returns the configured organization class name from options
      #
      # This value is used in the template to set the configuration.
      #
      # @return [String] the organization class name from options
      # @api private
      def organization_class_name
        options[:organization_class]
      end
    end
  end
end
