require 'test_helper'

class GeneratorServiceTest < ActiveSupport::TestCase
  test 'sends the campaign and its nation multipliers with every kind of request' do
    campaign = campaigns(:one)
    campaign.multiply_nations_on_five = '1'
    base = Rails.application.config.x.generator_service
    headers = { 'x-tenant-id' => campaign.id.to_s, 'x-nation-multiplier-five' => 'true', 'x-nation-multiplier-six' => 'false' }
    stub_request(:any, /#{Regexp.escape(base)}/).to_return(status: 200, body: '{}')

    service = GeneratorService.new(campaign: campaign)
    service.generate_factions({})
    service.generate_star_system({})
    service.lookup_star(stellar_type: 'G')

    assert_requested :post, "#{base}/factions", headers: headers
    assert_requested :post, "#{base}/star_system", headers: headers
    assert_requested :get, "#{base}/star?stellarType=G", headers: headers
  end

  test 'sends no campaign headers without a campaign' do
    assert_empty GeneratorService.campaign_headers(nil)
  end
end
