# frozen_string_literal: true

# Prints every subsector build in a campaign as JSON, for "deepnight:rebuild_sources". Reads only, and needs no deploy:
# the script is piped into the app that is already running.
#
#   Local:      SLUG=my-campaign bin/rails runner - < script/export_subsector_builds.rb > tmp/builds.json
#   Production: ssh USER@HOST 'docker exec -i -e SLUG=my-campaign \
#                 $(docker ps -q --filter label=service=traveller --filter label=role=web | head -n 1) \
#                 bin/rails runner -' < script/export_subsector_builds.rb > tmp/builds.json

slug = ENV['SLUG'].presence or abort 'SLUG is required'
campaign = Campaign.find_by(slug: slug) or abort "No campaign found with slug '#{slug}'"

Apartment::Tenant.switch(campaign.schema_name) do
  ActiveRecord::Base.transaction do
    ActiveRecord::Base.connection.execute('SET TRANSACTION READ ONLY')
    sectors = Sector.kept.includes(:subsectors).order(:x, :y).map do |sector|
      subsectors = sector.subsectors.sort_by(&:letter).map do |subsector|
        { index: subsector.letter, name: subsector.name, build: subsector.build, build_source: subsector.build_source }
      end
      { x: sector.x, y: sector.y, name: sector.name, abbreviation: sector.abbreviation, subsectors: subsectors }
    end
    puts JSON.generate(campaign: slug, sectors: sectors)
  end
end
