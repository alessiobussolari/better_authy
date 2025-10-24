# frozen_string_literal: true

module BetterAuthy
  # Base mailer for BetterAuthy emails
  class ApplicationMailer < ActionMailer::Base
    default from: "noreply@example.com"
    layout "mailer"

    private

    def app_name
      if defined?(Rails) && Rails.application
        Rails.application.class.module_parent_name
      else
        "App"
      end
    end
    helper_method :app_name
  end
end
