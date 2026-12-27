# What the Foundry VTT module is used for, one row per activity. The Campaigns total is the number of campaigns that used
# it. Campaigns are counted rather than people, because browsers often block the cookies of an embedded page, which makes
# each visit look like a new person.
class FeatureUsage::FoundryActivityMetric < FeatureUsage::BreakdownMetric
  STARMAP = 'starmap'
  SYSTEM_IMPORT = 'star_system_import'
  SUBSECTOR_IMPORT = 'subsector_import'
  REFRESH = 'refresh'
  SEARCH = 'search'

  ACTIVITIES = {
    STARMAP => 'Starmap opened',
    SYSTEM_IMPORT => 'Star system imported',
    SUBSECTOR_IMPORT => 'Subsector imported',
    REFRESH => 'Journal refreshed',
    SEARCH => 'Reference searched'
  }.freeze

  def title
    'Foundry use'
  end

  def events
    FeatureUsage::Foundry::USE_EVENTS
  end

  def filter_sql
    FeatureUsage::Foundry::FILTER_SQL
  end

  def group_sql
    ActiveRecord::Base.sanitize_sql_array([<<~SQL.squish, FeatureUsage::Foundry::STARMAP_EVENT, STARMAP, FeatureUsage::Foundry::REFRESHED_EVENT, REFRESH, FeatureUsage::Foundry::SEARCHED_EVENT, SEARCH])
      CASE ahoy_events.name WHEN ? THEN ? WHEN ? THEN ? WHEN ? THEN ?
      ELSE (ahoy_events.properties->>'content') || '_import' END
    SQL
  end

  def item_label
    'Activity'
  end

  def count_label
    'Times'
  end

  # Headline tile on the admin dashboard.
  def totals
    { foundry_campaigns: total[:campaigns] }
  end

  private

  def label_for(activity)
    ACTIVITIES.fetch(activity, activity)
  end

  def known_items
    ACTIVITIES.keys
  end
end
