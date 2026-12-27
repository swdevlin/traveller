# Reference searches from Foundry, by the GM and by players, and how many found nothing. Many that found nothing suggests
# that players look for books their referee has not made searchable.
class FeatureUsage::FoundrySearchMetric < FeatureUsage::BreakdownMetric
  SEARCHERS = { 'true' => 'GM', 'false' => 'Player' }.freeze

  def title
    'Foundry reference searches'
  end

  def event
    FeatureUsage::Foundry::SEARCHED_EVENT
  end

  def filter_sql
    FeatureUsage::Foundry::FILTER_SQL
  end

  def group_sql
    "ahoy_events.properties->>'referee'"
  end

  def item_label
    'Searched by'
  end

  def count_label
    'Searches'
  end

  def extra_columns
    [ConditionColumn.new(:found_nothing, 'Found nothing', "ahoy_events.properties->>'result_count' = '0'")]
  end

  private

  def label_for(referee)
    SEARCHERS.fetch(referee, referee)
  end

  def known_items
    SEARCHERS.keys
  end
end
