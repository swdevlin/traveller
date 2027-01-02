# frozen_string_literal: true

namespace :sectors do
  desc 'Write a JSON file of every star system and network link in a sector. ' \
       'Example: bin/rails "sectors:export_systems[my-campaign,Spinward Marches]". Optionally pass OUTPUT=path/to.json'
  task :export_systems, %i[campaign sector] => :environment do |_task, args|
    usage = 'Usage: bin/rails "sectors:export_systems[campaign-slug,Sector Name]"'
    slug = args[:campaign].presence or abort usage
    sector_name = args[:sector].presence or abort usage
    campaign = Campaign.find_by(slug: slug) or abort "No campaign found with slug '#{slug}'"

    Apartment::Tenant.switch(campaign.schema_name) do
      sectors = Sector.kept.where('LOWER(name) = LOWER(?)', sector_name).to_a
      abort "No sector named '#{sector_name}' in campaign '#{slug}'" if sectors.empty?
      abort "#{sectors.size} sectors are named '#{sector_name}' in campaign '#{slug}'" if sectors.many?

      sector = sectors.first

      path = ENV['OUTPUT'].presence || Rails.root.join('tmp', "#{slug}-#{sector.name.parameterize}-systems.json").to_s
      export = SectorSystemsExporter.new(sector).call
      File.write(path, JSON.generate(export))

      link_count = export[:network_links].values.sum(&:size)
      puts "Wrote #{export[:systems].size} system(s) and #{link_count} network link(s) from #{sector.name} to #{path}"
    end
  end
end
