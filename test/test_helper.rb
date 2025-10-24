# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)

require "minitest/autorun"
require "minitest/pride"

# Load Rails dependencies
require "active_support"
require "active_support/core_ext"

# Load Rails Engine for Rails engine gems
require "rails"
require "rails/engine"
require "rails/generators"
require "rails/generators/test_case"

require "better_authy"
