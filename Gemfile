source 'https://rubygems.org'

gem 'erb', '>= 6.0.4'

# Prism 2.x removed Prism::MissingNode, which refract (via phlex) needs at boot.
# Remove the pin once refract supports Prism 2.
gem 'prism', '~> 1.9'

# Bundle edge Rails instead: gem "rails", github: "rails/rails", branch: "main"
gem 'rails', '~> 8.1.4'
gem 'csv'
# The modern asset pipeline for Rails [https://github.com/rails/propshaft]
gem 'propshaft'
# Use sqlite3 as the database for Active Record
gem 'sqlite3', '>= 2.1'

# Use the Puma web server [https://github.com/puma/puma]
gem 'puma', '>= 8.0.2'
# Use JavaScript with ESM import maps [https://github.com/rails/importmap-rails]
gem 'importmap-rails'
# Hotwire's SPA-like page accelerator [https://turbo.hotwired.dev]
gem 'turbo-rails'
# Hotwire's modest JavaScript framework [https://stimulus.hotwired.dev]
gem 'stimulus-rails'
# Use Tailwind CSS [https://github.com/rails/tailwindcss-rails]
gem 'tailwindcss-rails'
# Build JSON APIs with ease [https://github.com/rails/jbuilder]
gem 'jbuilder'

# Use Active Model has_secure_password [https://guides.rubyonrails.org/active_model_basics.html#securepassword]
gem 'bcrypt', '~> 3.1.22'

# Track page-view activity (Referee vs Player) for the admin dashboard [https://github.com/ankane/ahoy]
gem 'ahoy_matey'

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem 'tzinfo-data', platforms: %i[ windows jruby ]

# Use the database-backed adapters for Rails.cache, Active Job, and Action Cable
gem 'solid_cache'
gem 'solid_queue'
gem 'solid_cable'
gem 'mission_control-jobs'

# Reduces boot times through caching; required in config/boot.rb
gem 'bootsnap', require: false

# Deploy this application anywhere as a Docker container [https://kamal-deploy.org]
gem 'kamal', require: false

# Add HTTP asset caching/compression and X-Sendfile acceleration to Puma [https://github.com/basecamp/thruster/]
gem 'thruster', require: false

# Use Active Storage variants [https://guides.rubyonrails.org/active_storage_overview.html#transforming-images]
gem 'image_processing', '~> 2.3'
gem 'ruby-vips', '~> 2.0'

gem 'pg'

gem 'dotenv-rails'

group :development, :test do
  # See https://guides.rubyonrails.org/debugging_rails_applications.html#debugging-with-the-debug-gem
  gem 'debug', platforms: %i[ mri windows ], require: 'debug/prelude'

  # Audits gems for known security defects (use config/bundler-audit.yml to ignore issues)
  gem 'bundler-audit', require: false

  # Static analysis for security vulnerabilities [https://brakemanscanner.org/]
  gem 'brakeman', '~> 8.1', require: false

  # Omakase Ruby styling [https://github.com/rails/rubocop-rails-omakase/]
  gem 'rubocop-rails-omakase', require: false

  gem 'overcommit', require: false
end

group :development do
  # Use console on exceptions pages [https://github.com/rails/web-console]
  gem 'web-console'

  # Per-request timing badge in the browser; add ?pp=help to a URL for its options
  gem 'rack-mini-profiler'
  # Sampling profiler behind rack-mini-profiler's ?pp=flamegraph, also usable from benchmarks/
  gem 'stackprof'

  # Iterations-per-second micro-benchmarks for scripts in benchmarks/
  gem 'benchmark-ips', require: false
end

group :test do
  # Use system testing [https://guides.rubyonrails.org/testing.html#system-testing]
  gem 'capybara'
  gem 'selenium-webdriver'
  gem 'webmock'
end

gem 'rack-cors'

gem 'pagy'

gem 'dry-schema'

gem 'commonmarker', '~> 3.0'

gem 'ultimate_turbo_modal', '~> 3.4'

gem 'discard'

gem 'ros-apartment', require: 'apartment'
gem 'ros-apartment-activejob', require: 'apartment-activejob'

gem 'chunky_png'

gem 'turbo_tour'

gem 'faultline', git: 'https://github.com/dlt/faultline.git', ref: '711362c44b14483c1748b4acff8cd9aa773e3e59'

gem 'rss'

gem 'openapi_first', '~> 4.5', group: :test
