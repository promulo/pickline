# frozen_string_literal: true

source "https://rubygems.org"

ruby "3.4.3"

gem "rails", "~> 7.2.0"
gem "pg", "~> 1.5"
gem "puma", "~> 6.4"
gem "bootsnap", require: false

group :development, :test do
  gem "debug", platforms: %i[mri windows]
  gem "rspec-rails", "~> 7.0"
  gem "factory_bot_rails", "~> 6.4"
  gem "shoulda-matchers", "~> 6.0"
end

group :development do
  gem "dotenv-rails"
  gem "rubocop-rails-omakase", require: false
end
