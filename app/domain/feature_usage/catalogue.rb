# Every metric shown on the admin metrics page. Metrics register themselves by
# subclassing FeatureUsage::Metric (or TableMetric), so to track a new feature:
# emit an Ahoy event carrying campaign_id and write a metric class for it.
module FeatureUsage::Catalogue
  # Page order. A metric not listed still appears, after these, by title, so
  # a new metric needs adding here only to place it somewhere else.
  ORDER = %w[
    FeatureUsage::StarmapMetric
    FeatureUsage::FoundryActivityMetric
    FeatureUsage::FoundrySearchMetric
    FeatureUsage::FoundryCampaignsMetric
    FeatureUsage::FoundryWindowsMetric
    FeatureUsage::RegenerationMetric
    FeatureUsage::PlanetMapsMetric
    FeatureUsage::OrbitAdvancesMetric
    FeatureUsage::RuleLookupMetric
    FeatureUsage::CommerceMetric
    FeatureUsage::HandoutsMetric
    FeatureUsage::HelpMetric
  ].freeze

  module_function

  def all(since: nil)
    metric_classes.map { |metric_class| metric_class.new(since: since) }.sort_by do |metric|
      [ORDER.index(metric.class.name) || ORDER.size, metric.title]
    end
  end

  # { column_key => count } across every metric, for headline tiles.
  def totals(since: nil)
    all(since: since).map(&:totals).reduce({}, :merge)
  end

  # Subclasses only register once loaded, which in development and test is
  # lazy, so load the namespace first. Resolving by name drops stale classes
  # left over from a code reload.
  def metric_classes
    Rails.autoloaders.main.eager_load_namespace(FeatureUsage)
    FeatureUsage::Metric.descendants.filter_map(&:name).uniq.map(&:constantize).reject(&:abstract?)
  end
end
