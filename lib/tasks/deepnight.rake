# frozen_string_literal: true

namespace :deepnight do
  desc 'Rebuild the Deepnight sector source files from a campaign\'s exported builds (see ' \
       'script/export_subsector_builds.rb). Lists the changes; pass WRITE=1 to make them. ' \
       'Example: bin/rails "deepnight:rebuild_sources[tmp/builds.json]"'
  task :rebuild_sources, %i[export] => :environment do |_task, args|
    path = args[:export].presence or abort 'Usage: bin/rails "deepnight:rebuild_sources[tmp/builds.json]"'
    abort "No file at #{path}" unless File.exist?(path)

    write = ENV['WRITE'] == '1'
    result = DeepnightSourceRebuilder.new(JSON.parse(File.read(path))).call(write: write)

    puts result.changed
    puts "Kept from the source files, no build in the campaign: #{result.kept.join(', ')}" if result.kept.any?
    puts 'Kept from the source files, INVALID build in the campaign:', result.invalid if result.invalid.any?
    puts "Not in the campaign, left alone: #{result.missing_sectors.join(', ')}" if result.missing_sectors.any?
    puts "No source file, ignored: #{result.unknown_sectors.join(', ')}" if result.unknown_sectors.any?
    puts "#{result.changed.size} change(s) #{write ? 'written' : 'found. Pass WRITE=1 to write them'}"
  rescue DeepnightSourceRebuilder::Mismatch => e
    abort "Nothing was written:\n#{e.message}"
  end
end
