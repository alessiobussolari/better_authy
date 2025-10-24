module BetterAuthy
  # Rails Engine for BetterAuthy
  #
  # This engine mounts BetterAuthy as a Rails Engine, providing authentication
  # routes, controllers, models, mailers, and jobs to the host application.
  #
  # The engine automatically:
  # - Registers routes at the mount point (default: /auth)
  # - Makes helpers available to the host application
  # - Loads initializers and configuration
  #
  # @example Mounting the engine in routes.rb
  #   Rails.application.routes.draw do
  #     mount BetterAuthy::Engine => "/auth"
  #   end
  #
  # @see https://guides.rubyonrails.org/engines.html Rails Engines Guide
  # @since 0.1.0
  class Engine < ::Rails::Engine
  end
end
