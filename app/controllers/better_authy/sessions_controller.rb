# frozen_string_literal: true

module BetterAuthy
  # Controller for managing user sessions (sign out)
  class SessionsController < ApplicationController
    include BetterAuthy::Authentication

    before_action :require_authentication!, only: [:destroy]

    # DELETE /auth/sign_out
    # Sign out the current user
    def destroy
      sign_out
      redirect_to after_sign_out_path, notice: "You have been signed out successfully"
    end

    private

    def after_sign_out_path
      if defined?(main_app) && main_app.respond_to?(:root_path)
        main_app.root_path
      else
        "/"
      end
    end
  end
end
