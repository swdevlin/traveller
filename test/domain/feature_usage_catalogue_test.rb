require 'test_helper'

class FeatureUsageCatalogueTest < ActiveSupport::TestCase
  test 'lists every concrete metric in page order and not the abstract bases' do
    classes = FeatureUsage::Catalogue.all.map(&:class)

    assert_equal [FeatureUsage::StarmapMetric, FeatureUsage::FoundryActivityMetric, FeatureUsage::FoundrySearchMetric,
                  FeatureUsage::FoundryCampaignsMetric, FeatureUsage::FoundryWindowsMetric, FeatureUsage::RegenerationMetric, FeatureUsage::PlanetMapsMetric, FeatureUsage::OrbitAdvancesMetric,
                  FeatureUsage::RuleLookupMetric, FeatureUsage::CommerceMetric, FeatureUsage::HandoutsMetric, FeatureUsage::HelpMetric], classes
  end

  test 'totals merge every metric column' do
    assert_equal %i[commerce_views commerce_passage commerce_freight commerce_mail commerce_trade foundry_campaigns foundry_starmap_opens foundry_imports foundry_refreshes foundry_searches handouts orbit_advances planet_maps regenerations rule_views rule_searches rule_results starmap_users].sort,
                 FeatureUsage::Catalogue.totals.keys.sort
  end
end
