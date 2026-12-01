# Help page views, one row per page, with how many distinct campaigns viewed
# each.
class FeatureUsage::HelpMetric < FeatureUsage::BreakdownMetric
  EVENT = 'Viewed help'
  INDEX_PAGE = 'index'

  def title
    'Help'
  end

  def position
    4
  end

  def event
    EVENT
  end

  def group_sql
    "ahoy_events.properties->>'page'"
  end

  def item_label
    'Page'
  end

  def count_label
    'Views'
  end

  private

  def label_for(page)
    page == INDEX_PAGE ? 'Help index' : page.titleize
  end
end
