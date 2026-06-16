# frozen_string_literal: true

require "simplecov"

formatters = [SimpleCov::Formatter::HTMLFormatter]

if ENV["CI"] || ENV["COVERALLS_REPO_TOKEN"]
  begin
    require "coveralls"
    formatters << Coveralls::SimpleCov::Formatter
  rescue LoadError
    # Coveralls is optional for local test runs.
  end
end

SimpleCov.formatter = SimpleCov::Formatter::MultiFormatter.new(formatters)
SimpleCov.start do
  add_filter "/spec/"
end

require "fair_champion_harvester"

RSpec.configure do |config|
  config.example_status_persistence_file_path = ".rspec_status"
  config.disable_monkey_patching!
  config.expect_with :rspec do |c|
    c.syntax = :expect
  end

  # Run :live examples by default; skip them with: rspec --tag ~live
  # Run only live examples with: rspec --tag live
end
