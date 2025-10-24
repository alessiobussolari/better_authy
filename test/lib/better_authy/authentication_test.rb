# frozen_string_literal: true

# From test/lib/better_authy -> test/test_helper.rb (up 2 levels)
require File.expand_path("../../test_helper", __dir__)

# Mock controller for testing Authentication concern
class MockController
  attr_accessor :session, :request, :performed_redirect

  # Mock helper_method (Rails controller method)
  def self.helper_method(*methods)
    # No-op for testing
  end

  include BetterAuthy::Authentication

  def initialize
    @session = {}
    @request = MockRequest.new
    @performed_redirect = nil
  end

  def reset_session
    @session = {}
  end

  def redirect_to(path, options = {})
    @performed_redirect = { path: path, options: options }
  end

  def main_app
    MockApp.new
  end
end

class MockRequest
  attr_accessor :remote_ip, :user_agent, :fullpath, :get, :xhr

  def initialize
    @remote_ip = "127.0.0.1"
    @user_agent = "TestAgent/1.0"
    @fullpath = "/test/path"
    @get = true
    @xhr = false
  end

  def get?
    @get
  end

  def xhr?
    @xhr
  end
end

class MockApp
  def root_path
    "/"
  end

  def sign_in_path
    "/sign_in"
  end
end

class AuthenticationTest < Minitest::Test
  def setup
    BetterAuthy.reset_configuration!
    @controller = MockController.new
  end

  # ==========================================
  # Tests for sign_in method
  # ==========================================

  def test_sign_in_resets_session_for_fixation_protection
    initial_session = @controller.session.object_id
    @controller.session[:some_data] = "value"

    user = create_mock_user
    @controller.sign_in(user)

    # Session should be reset (cleared)
    assert_nil @controller.session[:some_data], "Old session data should be cleared"
    assert @controller.session[:user_id], "User ID should be set after reset"
  end

  def test_sign_in_sets_session_user_id
    user = create_mock_user(id: 123)

    @controller.sign_in(user)

    assert_equal 123, @controller.session[:user_id]
  end

  def test_sign_in_sets_session_authenticated_at
    freeze_time = Time.now
    Time.stub :current, freeze_time do
      user = create_mock_user

      @controller.sign_in(user)

      assert_equal freeze_time.to_i, @controller.session[:authenticated_at]
    end
  end

  def test_sign_in_updates_user_activity
    user = create_mock_user(
      last_sign_in_at: nil,
      last_sign_in_ip: nil,
      sign_in_count: 0
    )

    freeze_time = Time.now
    Time.stub :current, freeze_time do
      @controller.sign_in(user)
    end

    assert_equal freeze_time, user.last_sign_in_at
    assert_equal "127.0.0.1", user.last_sign_in_ip
    assert_equal 1, user.sign_in_count
  end

  def test_sign_in_increments_sign_in_count
    user = create_mock_user(sign_in_count: 5)

    @controller.sign_in(user)

    assert_equal 6, user.sign_in_count
  end

  def test_sign_in_returns_user
    user = create_mock_user

    result = @controller.sign_in(user)

    assert_equal user, result
  end

  # ==========================================
  # Tests for sign_out method
  # ==========================================

  def test_sign_out_resets_session
    @controller.session[:user_id] = 123
    @controller.session[:authenticated_at] = Time.now.to_i

    @controller.sign_out

    assert_nil @controller.session[:user_id]
    assert_nil @controller.session[:authenticated_at]
  end

  def test_sign_out_clears_memoized_current_user
    user = create_mock_user(id: 123)

    User.stub :find_by, user do
      @controller.sign_in(user)

      # Access current_user to memoize it
      assert_equal user, @controller.current_user

      @controller.sign_out

      # current_user should now be nil
      assert_nil @controller.current_user
    end
  end

  def test_sign_out_returns_true
    result = @controller.sign_out

    assert_equal true, result
  end

  # ==========================================
  # Tests for current_user method
  # ==========================================

  def test_current_user_returns_nil_when_no_session
    assert_nil @controller.current_user
  end

  def test_current_user_returns_user_when_session_exists
    user = create_mock_user(id: 123)
    @controller.session[:user_id] = 123

    # Mock User.find_by
    User.stub :find_by, user do
      assert_equal user, @controller.current_user
    end
  end

  def test_current_user_memoizes_result
    user = create_mock_user(id: 123)
    @controller.session[:user_id] = 123

    call_count = 0
    User.stub :find_by, ->(id:) { call_count += 1; user } do
      @controller.current_user
      @controller.current_user
      @controller.current_user
    end

    assert_equal 1, call_count, "User.find_by should only be called once"
  end

  def test_current_user_signs_out_suspended_user
    user = create_mock_user(id: 123, suspended_at: Time.now)
    @controller.session[:user_id] = 123

    User.stub :find_by, user do
      result = @controller.current_user

      assert_nil result
      assert_nil @controller.session[:user_id], "Session should be cleared"
    end
  end

  def test_current_user_signs_out_locked_user
    user = create_mock_user(id: 123, locked_at: Time.now)
    @controller.session[:user_id] = 123

    User.stub :find_by, user do
      result = @controller.current_user

      assert_nil result
      assert_nil @controller.session[:user_id], "Session should be cleared"
    end
  end

  # ==========================================
  # Tests for user_signed_in? method
  # ==========================================

  def test_user_signed_in_returns_false_when_no_user
    refute @controller.user_signed_in?
  end

  def test_user_signed_in_returns_true_when_user_present
    user = create_mock_user(id: 123)
    @controller.session[:user_id] = 123

    User.stub :find_by, user do
      assert @controller.user_signed_in?
    end
  end

  # ==========================================
  # Tests for require_authentication! method
  # ==========================================

  def test_require_authentication_redirects_when_not_signed_in
    @controller.require_authentication!

    refute_nil @controller.performed_redirect
    assert_equal "/sign_in", @controller.performed_redirect[:path]
    assert @controller.performed_redirect[:options][:alert]
  end

  def test_require_authentication_stores_return_location
    @controller.require_authentication!

    assert_equal "/test/path", @controller.session[:return_to]
  end

  def test_require_authentication_does_nothing_when_signed_in
    user = create_mock_user(id: 123)
    @controller.session[:user_id] = 123

    User.stub :find_by, user do
      @controller.require_authentication!

      assert_nil @controller.performed_redirect
    end
  end

  # ==========================================
  # Tests for require_no_authentication! method
  # ==========================================

  def test_require_no_authentication_does_nothing_when_not_signed_in
    @controller.require_no_authentication!

    assert_nil @controller.performed_redirect
  end

  def test_require_no_authentication_redirects_when_signed_in
    user = create_mock_user(id: 123)
    @controller.session[:user_id] = 123

    User.stub :find_by, user do
      @controller.require_no_authentication!

      refute_nil @controller.performed_redirect
      assert_equal "/", @controller.performed_redirect[:path]
    end
  end

  # ==========================================
  # Tests for check_session_timeout method
  # ==========================================

  def test_check_session_timeout_does_nothing_for_fresh_session
    @controller.session[:authenticated_at] = Time.now.to_i

    @controller.check_session_timeout

    assert_nil @controller.performed_redirect
  end

  def test_check_session_timeout_signs_out_expired_session
    @controller.session[:authenticated_at] = (31.days.ago).to_i
    @controller.session[:user_id] = 123

    @controller.check_session_timeout

    assert_nil @controller.session[:user_id], "User should be signed out"
    refute_nil @controller.performed_redirect
    assert_equal "/sign_in", @controller.performed_redirect[:path]
  end

  # ==========================================
  # Helper methods
  # ==========================================

  private

  # Create a mock user object with test data
  def create_mock_user(attributes = {})
    MockUser.new(attributes)
  end
end

# Mock User class for testing
class MockUser
  attr_accessor :id, :email, :last_sign_in_at, :last_sign_in_ip, :sign_in_count,
                :suspended_at, :locked_at

  def initialize(attributes = {})
    @id = attributes[:id] || 1
    @email = attributes[:email] || "test@example.com"
    @last_sign_in_at = attributes[:last_sign_in_at]
    @last_sign_in_ip = attributes[:last_sign_in_ip]
    @sign_in_count = attributes[:sign_in_count] || 0
    @suspended_at = attributes[:suspended_at]
    @locked_at = attributes[:locked_at]
  end

  def update!(attributes)
    attributes.each do |key, value|
      send("#{key}=", value)
    end
  end

  def suspended?
    suspended_at.present?
  end

  def locked?
    locked_at.present?
  end

  def present?
    true
  end
end

# Mock User class for constantize
class User
  def self.find_by(id:)
    nil
  end
end
