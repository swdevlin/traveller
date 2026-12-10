# frozen_string_literal: true

# Renders a sector map (SectorsController#map) as the campaign's referee, with the SVG cache
# bypassed, and reports where each request's time went: loading the star systems, building the
# map data, and rendering the template. With CACHED=1 the SVG cache is an in-memory store, so
# the warm-up fills it and the timed runs measure cache hits.
#
#   bin/rails runner --skip-executor benchmarks/sector_map.rb <tenant schema> <sector id> [runs]
#   bin/rails runner --skip-executor benchmarks/sector_map.rb camp17 1 5
#   CACHED=1 bin/rails runner --skip-executor benchmarks/sector_map.rb camp17 1 5
#
# --skip-executor matters: each request runs in its own executor, as it would under Puma, and
# nested inside the runner's executor they leave it without an execution context when it exits.

abort 'Run this in development.' unless Rails.env.development?

schema, sector_id, runs = ARGV
abort 'Usage: bin/rails runner --skip-executor benchmarks/sector_map.rb <tenant schema> <sector id> [runs]' unless schema && sector_id
runs = (runs || 4).to_i

def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
def ms(seconds) = "#{(seconds * 1000).round}ms".rjust(7)

# Every request must render, not read the cached SVG, unless measuring cache hits.
Rails.cache = ENV['CACHED'] ? ActiveSupport::Cache::MemoryStore.new(size: 256.megabytes) : ActiveSupport::Cache::NullStore.new

# The dev server shows rack-mini-profiler results to every localhost client, so requests profiled
# here would turn up in the browser's badge; profiling would also slow what is being measured.
Rack::MiniProfiler.config.enabled = false if defined?(Rack::MiniProfiler)

PHASES = Hash.new(0.0)
SectorsController.prepend(Module.new do
  %i[sector_map_star_systems build_sector_map_data render_to_string].each do |phase|
    define_method(phase) do |*args, **kwargs, &block|
      started = now
      super(*args, **kwargs, &block)
    ensure
      PHASES[phase] += now - started
    end
  end
end)

def isolated(&) = Rails.application.executor.wrap(&)

campaign, session = isolated do
  found = Campaign.find_by!(schema_name: schema)
  [found, found.referee.sessions.create!]
end
begin
  jar = ActionDispatch::TestRequest.create.cookie_jar
  jar.signed[:session_id] = session.id
  client = ActionDispatch::Integration::Session.new(Rails.application)
  client.host! 'localhost'
  client.cookies['session_id'] = jar[:session_id]

  timings = Hash.new([].freeze)
  runs.times do |i|
    PHASES.clear
    started = now
    isolated { client.get "/c/#{campaign.slug}/sectors/#{sector_id}/map" }
    total = now - started
    abort "HTTP #{client.response.status}" unless client.response.ok?

    label = i.zero? ? 'warm-up' : "run #{i}"
    puts "#{label.ljust(8)} total #{ms(total)}   load #{ms(PHASES[:sector_map_star_systems])}   " \
         "build #{ms(PHASES[:build_sector_map_data])}   render #{ms(PHASES[:render_to_string])}   " \
         "#{client.response.body.bytesize / 1024}KiB"
    next if i.zero?

    timings[:total] += [total]
    PHASES.each { |phase, seconds| timings[phase] += [seconds] }
  end

  median = ->(values) { values.empty? ? 0.0 : values.sort[values.size / 2] } # a phase skipped on cache hits has no timings
  if timings.any?
    puts "median   total #{ms(median.(timings[:total]))}   load #{ms(median.(timings[:sector_map_star_systems]))}   " \
         "build #{ms(median.(timings[:build_sector_map_data]))}   render #{ms(median.(timings[:render_to_string]))}"
  end
ensure
  isolated { session.destroy }
end
