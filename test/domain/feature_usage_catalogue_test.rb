require 'test_helper'

class FeatureUsageCatalogueTest < ActiveSupport::TestCase
  test 'lists every concrete metric in page order and not the abstract bases' do
    classes = FeatureUsage::Catalogue.all.map(&:class)

    assert_equal [FeatureUsage::StarmapMetric, FeatureUsage::RegenerationMetric, FeatureUsage::PlanetMapsMetric,
                  FeatureUsage::RuleLookupMetric, FeatureUsage::HandoutsMetric, FeatureUsage::HelpMetric], classes
  end

  test 'totals merge every metric column' do
    assert_equal %i[handouts planet_maps regenerations rule_views rule_searches rule_results starmap_users].sort,
                 FeatureUsage::Catalogue.totals.keys.sort
  end
end
