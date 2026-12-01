require 'test_helper'

class Admin::MetricsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @campaign = campaigns(:one)
    @visit = Ahoy::Visit.create!(visit_token: SecureRandom.uuid, visitor_token: SecureRandom.uuid, started_at: 1.day.ago)
  end

  def track(name, time: 1.day.ago, visit: @visit, **properties)
    Ahoy::Event.create!(visit: visit, name: name, time: time, properties: { campaign_id: @campaign.id }.merge(properties))
  end

  test 'a logged-out request is 404' do
    get admin_metrics_url
    assert_response :not_found
  end

  test 'a non-admin request is 404' do
    sign_in_as users(:one)
    get admin_metrics_url
    assert_response :not_found
  end

  test 'counts each kind of handout with the distinct systems and campaigns it was generated for' do
    other = campaigns(:two)
    # Three planets in system 1, so three surveys but one system.
    3.times { |i| track('Generated handout', handout: 'class_iv_terrestrial_planet', star_system_id: 1, stellar_object_id: i) }
    # The same system id in another campaign is a different system.
    Ahoy::Event.create!(visit: @visit, name: 'Generated handout', time: 1.day.ago,
                        properties: { campaign_id: other.id, handout: 'class_iv_terrestrial_planet', star_system_id: 1,
                                      stellar_object_id: 1 })
    track('Generated handout', handout: 'system_survey_class_0_i', star_system_id: 2)

    sign_in_as users(:admin)
    get admin_metrics_url

    assert_response :success
    assert_select 'tbody tr', text: /Class IV survey, terrestrial planet\s*4\s*2\s*2/
    assert_select 'tbody tr', text: /System survey, Class 0\/I\s*1\s*1\s*1/
    assert_select 'tbody tr', text: /Class IV survey, star\s*0\s*0\s*0/
    assert_select 'tfoot tr', text: /Total\s*5\s*3\s*2/
  end

  test 'a main-world survey in each of several systems counts each system' do
    3.times { |i| track('Generated handout', handout: 'class_iv_terrestrial_planet', star_system_id: i, stellar_object_id: i) }

    sign_in_as users(:admin)
    get admin_metrics_url

    assert_select 'tbody tr', text: /Class IV survey, terrestrial planet\s*3\s*3\s*1/
  end

  test 'counts handouts recorded before kinds were tracked as the system overview' do
    2.times { |i| track('Generated handout', star_system_id: i) }
    track('Generated handout', handout: 'system_overview', star_system_id: 1)

    sign_in_as users(:admin)
    get admin_metrics_url

    assert_select 'tbody tr', text: /System Overview\s*3\s*2\s*1/
  end

  test 'counts each kind of regeneration with the distinct records and campaigns' do
    # One world rerolled three times, another once.
    3.times { track('Regenerated content', regenerated: 'stellar_object_characteristics', record_id: 1) }
    track('Regenerated content', regenerated: 'stellar_object_characteristics', record_id: 2)
    track('Regenerated content', regenerated: 'star_system', record_id: 1)
    track('Regenerated content', regenerated: 'all_sectors', record_id: nil)

    sign_in_as users(:admin)
    get admin_metrics_url

    assert_select 'tbody tr', text: /Stellar object characteristics\s*4\s*2\s*1/
    assert_select 'tbody tr', text: /Star system replaced\s*1\s*1\s*1/
    assert_select 'tbody tr', text: /Subsector regenerated\s*0\s*0\s*0/
    assert_select 'tbody tr', text: /All sectors regenerated\s*1\s*0\s*1/
  end

  test 'counts rule lookup views, searches and results separately' do
    2.times { track('Viewed rule search') }
    5.times { track('Searched rules') }
    3.times { track('Expanded rule results') }

    sign_in_as users(:admin)
    get admin_metrics_url

    assert_response :success
    %w[2 5 3].each { |count| assert_select 'tbody td.text-right', text: count, count: 1 }
  end

  test 'counts starmap users distinctly' do
    2.times { track('Used starmap') }
    2.times do
      track('Used starmap', visit: Ahoy::Visit.create!(visit_token: SecureRandom.uuid, visitor_token: SecureRandom.uuid,
                                                         started_at: 1.day.ago))
    end

    sign_in_as users(:admin)
    get admin_metrics_url

    assert_select 'tbody td.text-right', text: '3', count: 1
  end

  test 'counts help views and distinct campaigns per page' do
    other = campaigns(:two)
    3.times { track('Viewed help', page: 'star_systems_show') }
    Ahoy::Event.create!(visit: @visit, name: 'Viewed help', time: 1.day.ago,
                        properties: { campaign_id: other.id, page: 'star_systems_show' })
    track('Viewed help', page: 'index')

    sign_in_as users(:admin)
    get admin_metrics_url

    assert_response :success
    assert_select 'tbody tr', text: /Star Systems Show\s*4\s*2/
    assert_select 'tbody tr', text: /Help index\s*1\s*1/
    assert_select 'tfoot td.text-right', text: '5', count: 1
  end

  test 'the window limits the counts' do
    track('Generated handout', handout: 'system_overview', star_system_id: 1)
    track('Generated handout', handout: 'system_overview', time: 20.days.ago, star_system_id: 2)
    track('Generated handout', handout: 'system_overview', time: 60.days.ago, star_system_id: 3)

    sign_in_as users(:admin)

    get admin_metrics_url(window: '7d')
    assert_select 'tbody tr', text: /System Overview\s*1\s*1\s*1/

    get admin_metrics_url
    assert_select 'tbody tr', text: /System Overview\s*2\s*2\s*1/

    get admin_metrics_url(window: 'all')
    assert_select 'tbody tr', text: /System Overview\s*3\s*3\s*1/
  end

  test 'shows each section table with a zero total row when there is no activity' do
    sign_in_as users(:admin)
    get admin_metrics_url

    assert_response :success
    assert_select 'table', count: FeatureUsage::Catalogue.all.size
    assert_select 'tfoot th', text: 'Total', count: FeatureUsage::Catalogue.all.size
    assert_select 'tbody td', text: 'No activity in this period.', count: FeatureUsage::Catalogue.all.size
  end

  test 'an unknown window falls back to the default' do
    sign_in_as users(:admin)
    get admin_metrics_url(window: 'bogus')
    assert_response :success
  end
end
