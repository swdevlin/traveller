require 'test_helper'

class CampaignRoutesTest < ActionDispatch::IntegrationTest
  # Browsers and crawlers send `${campaignSlug}` percent-encoded, as seen in production.
  MALFORMED_SLUG = '$%7BcampaignSlug%7D'.freeze

  test 'campaign root redirects to the sectors page' do
    get '/c/camp-one'

    assert_redirected_to '/c/camp-one/sectors'
  end

  test 'a slug outside the campaign slug format is not routed' do
    get "/c/#{MALFORMED_SLUG}"

    assert_response :not_found
  end

  test 'a malformed slug under a nested campaign path is not routed' do
    get "/c/#{MALFORMED_SLUG}/sectors"

    assert_response :not_found
  end
end
