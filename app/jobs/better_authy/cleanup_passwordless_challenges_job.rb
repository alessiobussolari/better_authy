# frozen_string_literal: true

module BetterAuthy
  # Background job to clean up expired and old passwordless challenges
  #
  # This job removes:
  # - Expired challenges (expires_at < now)
  # - Old verified challenges (verified_at < 24 hours ago)
  #
  # Should be scheduled to run hourly via cron or similar.
  #
  # @example Schedule with whenever gem
  #   every 1.hour do
  #     runner "BetterAuthy::CleanupPasswordlessChallengesJob.perform_later"
  #   end
  class CleanupPasswordlessChallengesJob < ApplicationJob
    queue_as :default

    # Perform the cleanup
    def perform
      challenge_class = BetterAuthy.configuration
        .passwordless_challenge_class_name.constantize

      # Delete expired challenges
      expired_count = challenge_class
        .where("expires_at < ?", Time.current)
        .delete_all

      # Delete old verified challenges (keep for 24 hours for audit purposes)
      verified_count = challenge_class
        .where("verified_at < ?", 24.hours.ago)
        .delete_all

      Rails.logger.info(
        "Cleaned up #{expired_count} expired and #{verified_count} old " \
        "passwordless challenges"
      ) if defined?(Rails)

      {
        expired_count: expired_count,
        verified_count: verified_count,
        total_count: expired_count + verified_count
      }
    end
  end
end
