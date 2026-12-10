# frozen_string_literal: true

# Iterations per second of the SubsectorsHelper calls the hex map templates make, most of them
# thousands of times per render, and of a route helper against the cached-prefix map_member_path.
#
#   bin/rails runner benchmarks/map_helpers.rb <tenant schema>
#   bin/rails runner benchmarks/map_helpers.rb camp17

require 'benchmark/ips'

abort 'Run this in development.' unless Rails.env.development?

schema = ARGV.first
abort 'Usage: bin/rails runner benchmarks/map_helpers.rb <tenant schema>' unless schema

campaign = Campaign.find_by!(schema_name: schema)
Current.campaign = campaign

controller = SectorsController.new
controller.request = ActionDispatch::TestRequest.create
controller.params = { campaign_slug: campaign.slug }
view = controller.view_context

Apartment::Tenant.switch(schema) do
  system = StarSystem.first or abort "#{schema} has no star systems."

  size = view.effective_hex_size

  Benchmark.ips do |x|
    x.report('effective_hex_size') { view.effective_hex_size }
    x.report('hex_center') { view.hex_center(17, 23, size) }
    x.report('hex_polygon_points') { view.hex_polygon_points(412.5, 318.2, size) }
  end

  Benchmark.ips do |x|
    x.report('star_system_path') { view.star_system_path(system) }
    x.report('map_member_path') { view.map_member_path(:star_system_path, system) }
    x.compare!
  end
end
