# frozen_string_literal: true

# rack-mini-profiler is a development gem: this is a no-op elsewhere.
if defined?(Rack::MiniProfiler)
  # Without this, a Turbo Drive visit swaps in the new <body> and the timing badge goes with it,
  # so the badge only showed on full page loads.
  Rack::MiniProfiler.config.enable_hotwire_turbo_drive_support = true

  # Adds m (minimise) and c (clear) buttons to the badge. Without them, once the badge's
  # request list is expanded nothing collapses it again short of reloading the page.
  Rack::MiniProfiler.config.show_controls = true

  # Static images and the Action Cable socket only add rows that bury the page's own requests.
  Rack::MiniProfiler.config.skip_paths = Array(Rack::MiniProfiler.config.skip_paths) + %w[/cable /stellar_objects/]
end
