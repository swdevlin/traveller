# Use of the Foundry VTT module by campaign, with the version of the module it last used. The embedded starmap does not
# say its version, so a campaign that only opens the starmap has none.
class FeatureUsage::FoundryCampaignsMetric < FeatureUsage::TableMetric
  UNKNOWN_VERSION = 'Unknown'

  def title
    'Foundry use by campaign'
  end

  def columns
    @columns ||= [
      column(:foundry_starmap_opens, 'Starmap', FeatureUsage::Foundry::STARMAP_EVENT),
      column(:foundry_imports, 'Imports', FeatureUsage::Foundry::IMPORTED_EVENT),
      column(:foundry_refreshes, 'Refreshes', FeatureUsage::Foundry::REFRESHED_EVENT),
      column(:foundry_searches, 'Searches', FeatureUsage::Foundry::SEARCHED_EVENT)
    ]
  end

  # The version goes before the last column, which is when it was last used.
  def headers
    super.insert(-2, Header.new('Module version', false))
  end

  def footer
    super.insert(-2, Cell.new(text: nil))
  end

  private

  def column(key, label, event)
    FeatureUsage::Column.new(key: key, label: label, event: event, where: FeatureUsage::Foundry::PROPERTIES)
  end

  def row_for(campaign, column_counts, last_at)
    super&.tap { |_campaign, cells| cells.insert(-2, Cell.new(text: versions.fetch(campaign.id, UNKNOWN_VERSION))) }
  end

  # { campaign_id => version } from each campaign's latest event that has one, whenever that was.
  def versions
    @versions ||= Ahoy::Event.where(FeatureUsage::Foundry::FILTER_SQL)
                             .where("properties->>'client_version' IS NOT NULL")
                             .order(Arel.sql("(properties->>'campaign_id')::bigint, time DESC"))
                             .pluck(Arel.sql("DISTINCT ON ((properties->>'campaign_id')::bigint) (properties->>'campaign_id')::bigint"),
                                    Arel.sql("properties->>'client_version'"))
                             .to_h
  end
end
