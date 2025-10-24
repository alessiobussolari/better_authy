require_relative "lib/better_authy/version"

Gem::Specification.new do |spec|
  spec.name        = "better_authy"
  spec.version     = BetterAuthy::VERSION
  spec.authors     = [ "alessiobussolari" ]
  spec.email       = [ "alessio@cosmic.tech" ]
  spec.homepage    = "https://github.com/alessiobussolari/better_authy"
  spec.summary     = "Passwordless-first authentication for Rails 8.1+"
  spec.description = "A modern, passwordless-first authentication solution for Ruby on Rails applications with support for magic links, TOTP/HOTP, device recognition, and comprehensive security features."
  spec.license     = "MIT"

  # Prevent pushing this gem to RubyGems.org during development
  spec.metadata["allowed_push_host"] = "https://rubygems.org"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "https://github.com/alessiobussolari/better_authy"
  spec.metadata["changelog_uri"] = "https://github.com/alessiobussolari/better_authy/blob/main/CHANGELOG.md"

  spec.files = Dir.chdir(File.expand_path(__dir__)) do
    Dir["{app,config,db,lib}/**/*", "MIT-LICENSE", "Rakefile", "README.md"]
  end

  spec.add_dependency "rails", ">= 8.1.0"
  spec.add_dependency "bcrypt", "~> 3.1"
end
