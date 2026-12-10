# frozen_string_literal: true

# Saves the output of every page that draws a hex map, so a refactor of the map code can be
# checked for byte-identical output: snapshot before, change the code, snapshot again, diff.
# Requests run as the campaign's referee with caches bypassed. Per-request tokens are blanked in
# HTML pages; for pages that roll dice only the <svg> elements are kept. The poster is saved as the
# SVG it would be converted to PDF from, as PDFs embed a timestamp.
#
#   bin/rails runner --skip-executor benchmarks/map_snapshots.rb <tenant schema> <sector id> <output dir>
#   bin/rails runner --skip-executor benchmarks/map_snapshots.rb camp17 1 tmp/map_snapshots/before
#   diff -r tmp/map_snapshots/before tmp/map_snapshots/after
#
# --skip-executor: see benchmarks/sector_map.rb.

abort 'Run this in development.' unless Rails.env.development?

schema, sector_id, out_dir = ARGV
abort 'Usage: bin/rails runner --skip-executor benchmarks/map_snapshots.rb <tenant schema> <sector id> <output dir>' unless out_dir

Rails.cache = ActiveSupport::Cache::NullStore.new
# The dev server shows rack-mini-profiler results to every localhost client, so requests profiled
# here would turn up in the browser's badge; profiling would also slow what is being measured.
Rack::MiniProfiler.config.enabled = false if defined?(Rack::MiniProfiler)
SvgPdf.singleton_class.prepend(Module.new { def render(svg) = svg })

def isolated(&) = Rails.application.executor.wrap(&)

campaign, session, paths = isolated do
  found = Campaign.find_by!(schema_name: schema)
  Apartment::Tenant.switch(schema) do
    sector = Sector.kept.find(sector_id)
    subsector = sector.subsectors.order(:id).first or abort 'The sector has no subsectors.'
    systems = StarSystem.joins(:parsec).where(parsecs: { sector_id: sector.id }).order(:id).limit(2).to_a
    system = systems.first
    route = JumpRoute.joins(:jump_route_links).merge(JumpRouteLink.where(from_star_system_id: system.id)).first ||
            JumpRoute.first
    base = "/c/#{found.slug}"

    list = {
      'sector_map' => "#{base}/sectors/#{sector.id}/map",
      'sector_map_compact' => "#{base}/sectors/#{sector.id}/map?compact=1&transparent=1",
      'sector_poster' => "#{base}/sectors/#{sector.id}/poster",
      'sector_show' => "#{base}/sectors/#{sector.id}",
      'star_system_map' => "#{base}/star_systems/#{system.id}/map",
      'star_system_show' => "#{base}/star_systems/#{system.id}",
      'star_system_move_modal' => "#{base}/star_systems/#{system.id}/move_modal",
      'star_system_link_modal' => "#{base}/star_systems/#{system.id}/link_modal",
      'campaign_settings' => "#{base}/settings/campaign"
    }
    %w[map strategic_map heat_map resource_map tech_level_map habitability_map government_map].each do |kind|
      list["subsector_#{kind}"] = "#{base}/subsectors/#{subsector.id}/#{kind}"
    end
    list['commerce (svg only)'] = "#{base}/commerce?from_id=#{systems[0].id}&to_id=#{systems[1].id}" if systems.size == 2
    list['jump_route_map'] = "#{base}/jump_routes/#{route.id}/map" if route
    list['jump_route_show'] = "#{base}/jump_routes/#{route.id}" if route

    [found, found.referee.sessions.create!, list]
  end
end

begin
  jar = ActionDispatch::TestRequest.create.cookie_jar
  jar.signed[:session_id] = session.id
  client = ActionDispatch::Integration::Session.new(Rails.application)
  client.host! 'localhost'
  client.cookies['session_id'] = jar[:session_id]

  FileUtils.mkdir_p(out_dir)
  paths.each do |name, path|
    isolated { client.get path }
    body = client.response.body
    type = client.response.media_type
    if name.end_with?(' (svg only)')
      name = name.delete_suffix(' (svg only)')
      body = Nokogiri::HTML5(body).css('svg').select { |svg| svg.ancestors('svg').empty? }.map(&:to_html).join("\n")
      extension = 'svgs'
    elsif type == 'text/html'
      body = body.gsub(/((?:name="csrf-token" content|name="authenticity_token" value|nonce)=")[^"]*/, '\1')
      extension = 'html'
    else
      extension = type == 'application/pdf' ? 'svg' : Mime::Type.lookup(type).symbol
    end
    File.binwrite(File.join(out_dir, "#{name}.#{extension}"), body)
    puts "#{client.response.status}  #{(body.bytesize / 1024).to_s.rjust(5)}KiB  #{name}.#{extension}"
  end
ensure
  isolated { session.destroy }
end
