# frozen_string_literal: true

module BetterAuthy
  # Base controller for BetterAuthy controllers
  class ApplicationController < ActionController::Base
    protect_from_forgery with: :exception
  end
end
