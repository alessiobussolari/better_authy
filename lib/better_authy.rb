require "better_authy/version"
require "better_authy/configuration"
require "better_authy/engine"
require "better_authy/token_hasher"
require "better_authy/password_hasher"
require "better_authy/authentication"
require "better_authy/services/passwordless_service"

# BetterAuthy provides passwordless-first authentication for Rails 8.1+ applications.
#
# This is a mountable Rails Engine that provides secure, modern authentication
# with support for passwordless login, multi-factor authentication, device recognition,
# and fully customizable model names.
#
# @example Basic configuration in an initializer
#   BetterAuthy.configure do |config|
#     config.user_class_name = "Admin"
#     config.organization_class_name = "Team"
#   end
#
# @example Accessing configuration
#   BetterAuthy.configuration.user_class_name
#   # => "Admin"
#
# @example Using authentication in controllers
#   class ApplicationController < ActionController::Base
#     include BetterAuthy::Authentication
#   end
#
# @see Configuration
# @see Authentication
# @see Services::PasswordlessService
# @since 0.1.0
module BetterAuthy
  class << self
    # @!attribute [w] configuration
    #   Sets the configuration object
    #   @return [Configuration]
    attr_writer :configuration

    # Returns the current configuration or creates a new one
    #
    # This method uses memoization to ensure only one configuration
    # instance exists per application lifecycle.
    #
    # @return [Configuration] the current configuration object
    #
    # @example
    #   config = BetterAuthy.configuration
    #   config.user_class_name # => "User"
    def configuration
      @configuration ||= Configuration.new
    end

    # Configures BetterAuthy with a block
    #
    # This is the primary way to configure BetterAuthy in an initializer.
    # The configuration is thread-safe and should be set once during
    # application initialization.
    #
    # @yield [configuration] Yields the configuration object to the block
    # @yieldparam configuration [Configuration] the configuration object
    # @return [Configuration] the configuration object after yielding
    #
    # @example Configure with custom model names
    #   BetterAuthy.configure do |config|
    #     config.user_class_name = "Admin"
    #     config.organization_class_name = "Workspace"
    #   end
    #
    # @see Configuration
    def configure
      yield(configuration)
    end

    # Resets configuration to default values
    #
    # This method is primarily used for testing to ensure a clean state
    # between test runs. Should not be called in production code.
    #
    # @return [Configuration] a new configuration object with default values
    #
    # @api private
    # @example In a test teardown
    #   teardown do
    #     BetterAuthy.reset_configuration!
    #   end
    def reset_configuration!
      @configuration = Configuration.new
    end
  end
end
