# frozen_string_literal: true

module BetterAuthy
  # Authentication concern for controllers
  #
  # Provides session management, sign in/out, current user,
  # and authentication filters with session fixation protection.
  #
  # @example Include in ApplicationController
  #   class ApplicationController < ActionController::Base
  #     include BetterAuthy::Authentication
  #   end
  #
  # @example Protect a controller action
  #   class DashboardController < ApplicationController
  #     before_action :require_authentication!
  #   end
  module Authentication
    extend ActiveSupport::Concern

    included do
      # Define helper methods dynamically based on configured user class
      model_name = BetterAuthy.configuration.user_class_name.underscore

      # Always provide generic current_user and user_signed_in?
      helper_method :current_user, :user_signed_in?

      # Also provide model-specific helpers (current_admin, admin_signed_in?, etc.)
      unless model_name == "user"
        define_method("current_#{model_name}") do
          current_user
        end

        define_method("#{model_name}_signed_in?") do
          user_signed_in?
        end

        define_method("require_#{model_name}!") do
          require_authentication!
        end

        helper_method "current_#{model_name}", "#{model_name}_signed_in?"
      end
    end

    # Sign in a user
    #
    # CRITICAL: Calls reset_session first for session fixation protection
    #
    # @param user [ActiveRecord::Base] the user to sign in
    # @param remember [Boolean] whether to remember the user (Phase 09)
    # @return [ActiveRecord::Base] the signed-in user
    def sign_in(user, remember: false)
      # CRITICAL: Reset session to prevent fixation attack
      reset_session

      # Set session data
      session[:user_id] = user.id
      session[:authenticated_at] = Time.current.to_i

      # Update user activity
      user.update!(
        last_sign_in_at: Time.current,
        last_sign_in_ip: request.remote_ip,
        sign_in_count: user.sign_in_count + 1
      )

      # Remember me (Phase 09 placeholder)
      if remember
        remember_device_for(user)
      end

      user
    end

    # Sign out the current user
    #
    # @return [true]
    def sign_out
      # Forget device (Phase 09 placeholder)
      forget_device

      # Clear session
      reset_session

      # Clear memoized current_user
      @current_user = nil

      true
    end

    # Get the current signed-in user
    #
    # @return [ActiveRecord::Base, nil] the current user or nil
    def current_user
      return @current_user if defined?(@current_user)

      @current_user = if session[:user_id]
        user_class.find_by(id: session[:user_id])
      end

      # Check if user is suspended or locked
      if @current_user && (user_suspended?(@current_user) || user_locked?(@current_user))
        sign_out
        @current_user = nil
      end

      @current_user
    end

    # Check if a user is signed in
    #
    # @return [Boolean]
    def user_signed_in?
      current_user.present?
    end

    # Require authentication
    #
    # Redirects to sign-in page if not authenticated
    def require_authentication!
      unless user_signed_in?
        store_location_for_return
        redirect_to sign_in_path, alert: "You must be signed in to continue"
      end
    end

    # Require NO authentication (for sign-in, registration pages)
    #
    # Redirects to after_sign_in_path if already authenticated
    def require_no_authentication!
      if user_signed_in?
        redirect_to after_sign_in_path, notice: "You are already signed in"
      end
    end

    # Check if session has timed out
    #
    # Call this in a before_action to enforce session timeout
    def check_session_timeout
      if session[:authenticated_at]
        authenticated_at = Time.at(session[:authenticated_at])
        timeout = session_timeout_duration

        if authenticated_at < timeout.ago
          sign_out
          redirect_to sign_in_path, alert: "Your session has expired. Please sign in again."
        end
      end
    end

    private

    # Get the configured user class
    #
    # @return [Class]
    def user_class
      BetterAuthy.configuration.user_class_name.constantize
    end

    # Check if user is suspended
    #
    # @param user [ActiveRecord::Base]
    # @return [Boolean]
    def user_suspended?(user)
      user.respond_to?(:suspended?) && user.suspended?
    end

    # Check if user is locked
    #
    # @param user [ActiveRecord::Base]
    # @return [Boolean]
    def user_locked?(user)
      user.respond_to?(:locked?) && user.locked?
    end

    # Get session timeout duration
    #
    # @return [ActiveSupport::Duration]
    def session_timeout_duration
      30.days # Default, will be configurable
    end

    # Get sign-in path
    #
    # @return [String]
    def sign_in_path
      if defined?(main_app) && main_app.respond_to?(:sign_in_path)
        main_app.sign_in_path
      else
        "/"
      end
    end

    # Get after sign-in path
    #
    # @return [String]
    def after_sign_in_path
      stored_location || default_after_sign_in_path
    end

    # Get default after sign-in path
    #
    # @return [String]
    def default_after_sign_in_path
      if defined?(main_app) && main_app.respond_to?(:root_path)
        main_app.root_path
      else
        "/"
      end
    end

    # Store current location for return after sign-in
    def store_location_for_return
      session[:return_to] = request.fullpath if request.get? && !request.xhr?
    end

    # Get and clear stored location
    #
    # @return [String, nil]
    def stored_location
      session.delete(:return_to)
    end

    # Remember device (Phase 09 placeholder)
    #
    # @param user [ActiveRecord::Base]
    def remember_device_for(user)
      # Will be implemented in Phase 09
    end

    # Forget device (Phase 09 placeholder)
    def forget_device
      # Will be implemented in Phase 09
    end
  end
end
