# frozen_string_literal: true

module BetterAuthy
  # Mailer for sending passwordless authentication emails
  #
  # Handles sending magic links and one-time codes to users
  # for passwordless sign-in.
  class PasswordlessMailer < ApplicationMailer
    # Send a magic link email
    #
    # @param user [ActiveRecord::Base] the user to send to
    # @param token [String] the magic link token (UUID)
    # @param url_options [Hash] options for URL generation
    def magic_link(user, token, url_options: {})
      @user = user
      @token = token
      @expires_in = "15 minutes"

      # For now, just store the token in an instance variable
      # In a real app, this would generate a proper URL
      @magic_link_url = "http://example.com/auth/passwordless/verify?token=#{token}"

      mail(
        to: @user.email,
        subject: "Sign in to #{app_name}"
      )
    end

    # Send a one-time code email
    #
    # @param user [ActiveRecord::Base] the user to send to
    # @param code [String] the 6-digit code
    def one_time_code(user, code)
      @user = user
      @code = code
      @expires_in = "15 minutes"

      mail(
        to: @user.email,
        subject: "Your sign-in code for #{app_name}"
      )
    end

    private

    def app_name
      if defined?(Rails) && Rails.application
        Rails.application.class.module_parent_name
      else
        "App"
      end
    end
  end
end
