# frozen_string_literal: true

module BetterAuthy
  # Controller for passwordless authentication
  class PasswordlessController < ApplicationController
    include BetterAuthy::Authentication

    before_action :require_no_authentication!, only: [:new, :create, :verify]

    # GET /auth/passwordless/new
    # Show form to request passwordless challenge
    def new
      # Render sign-in form (will be implemented in Phase 13 - View Generators)
    end

    # POST /auth/passwordless
    # Request a passwordless challenge (magic link or code)
    def create
      result = Services::PasswordlessService.request_challenge(
        email: params[:email],
        delivery_method: params[:delivery_method] || "email",
        request: request
      )

      if result[:success]
        respond_to do |format|
          format.html do
            redirect_to root_path, notice: "Check your email for a sign-in link"
          end
          format.json do
            render json: {
              success: true,
              message: "Check your email for a sign-in link"
            }
          end
        end
      else
        respond_to do |format|
          format.html do
            flash[:alert] = error_message(result[:error])
            render :new, status: :unprocessable_entity
          end
          format.json do
            render json: {
              success: false,
              error: error_message(result[:error])
            }, status: :unprocessable_entity
          end
        end
      end
    end

    # GET /auth/passwordless/verify
    # Verify a passwordless challenge token
    def verify
      result = Services::PasswordlessService.verify_challenge(
        token: params[:token],
        request: request
      )

      if result[:success]
        sign_in(result[:user])
        redirect_to after_sign_in_path, notice: "Signed in successfully"
      else
        redirect_to sign_in_path, alert: error_message(result[:error])
      end
    end

    private

    def error_message(error_key)
      case error_key
      when :suspended
        "Your account has been suspended"
      when :locked
        "Your account has been locked"
      when :invalid_token
        "Invalid or expired sign-in link"
      when :already_used
        "This sign-in link has already been used"
      when :expired
        "This sign-in link has expired"
      else
        "An error occurred. Please try again"
      end
    end

    def root_path
      if defined?(main_app) && main_app.respond_to?(:root_path)
        main_app.root_path
      else
        "/"
      end
    end
  end
end
