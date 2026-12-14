# frozen_string_literal: true

namespace :hydrographics do
  desc 'Convert stored hydrographics to the generator layout (distribution as { roll, description, effect }, plus ' \
       'geography and previousLiquid). Run after deploying; safe to stop and run again. Optionally pass SLUG=my-slug ' \
       'to target one campaign, or BATCH_SIZE=500 (default 1000).'
  task backfill: :environment do
    campaigns = ENV['SLUG'].present? ? Campaign.where(slug: ENV['SLUG']) : Campaign.order(:id)
    abort "No campaign found with slug '#{ENV['SLUG']}'" if campaigns.empty?

    batch_size = ENV.fetch('BATCH_SIZE', HydrographicsBackfill::DEFAULT_BATCH_SIZE)
    $stdout.sync = true
    grand = { scanned: 0, converted: 0 }
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)

    campaigns.to_a.each.with_index(1) do |campaign, index|
      Apartment::Tenant.switch(campaign.schema_name) do
        campaign_started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        label = "[#{index}/#{campaigns.size}] #{campaign.slug}"
        totals = HydrographicsBackfill.new(batch_size: batch_size).call do |progress|
          print "\r#{label}: scanned #{progress[:scanned]}, converted #{progress[:converted]}"
        end
        elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - campaign_started
        rate = elapsed.positive? ? (totals[:scanned] / elapsed).round : totals[:scanned]
        puts "\r#{label}: converted #{totals[:converted]} of #{totals[:scanned]} in #{elapsed.round(1)}s (#{rate} rows/s)"
        grand.merge!(totals) { |_key, sum, value| sum + value }
      end
    end

    elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
    puts "Done: converted #{grand[:converted]} of #{grand[:scanned]} in #{elapsed.round(1)}s"
  end
end
