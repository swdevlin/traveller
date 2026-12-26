# frozen_string_literal: true

require 'test_helper'

class CampaignSettingsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @campaign = campaigns(:one)
    self.default_url_options = { campaign_slug: @campaign.slug }
  end

  test 'show renders' do
    sign_in_as users(:one)

    get campaign_settings_url

    assert_response :success
  end

  test 'show links to the API documentation for the campaign' do
    sign_in_as users(:one)

    get campaign_settings_url

    assert_select "a[href='#{api_docs_path(campaign: @campaign.slug)}']", text: /API documentation/
  end

  test 'edit renders' do
    sign_in_as users(:one)

    get edit_campaign_settings_url

    assert_response :success
  end

  test 'update stores the sector and subsector capital colours' do
    sign_in_as users(:one)

    patch campaign_settings_url, params: {
      campaign: {
        name: @campaign.name,
        sector_capital_colour: '#ff0000',
        subsector_capital_colour: '#00ff00'
      }
    }

    assert_redirected_to campaign_settings_url
    @campaign.reload

    assert_equal '#ff0000', @campaign.sector_capital_colour
    assert_equal '#00ff00', @campaign.subsector_capital_colour
  end

  test 'update stores the jump log display settings' do
    sign_in_as users(:one)

    patch campaign_settings_url, params: {
      campaign: {
        name: @campaign.name,
        jump_log_display: 'both',
        jump_log_fill_colour: '#112233',
        jump_log_line_colour: '#445566',
        jump_log_line_style: 'dotted',
        jump_log_line_width: '6'
      }
    }

    assert_redirected_to campaign_settings_url
    settings = @campaign.reload.jump_log_display_settings

    assert_equal 'both', settings[:display]
    assert_equal '#112233', settings[:fill_colour]
    assert_equal '#445566', settings[:line_colour]
    assert_equal 'dotted', settings[:line_style]
    assert_equal 6, settings[:line_width]
  end

  test 'update stores the hex size' do
    sign_in_as users(:one)

    patch campaign_settings_url, params: {
      campaign: {
        name: @campaign.name,
        hex_size: 'large'
      }
    }

    assert_redirected_to campaign_settings_url
    @campaign.reload

    assert_equal 'large', @campaign.hex_size
    assert_equal 50, @campaign.hex_size_value
  end

  test 'update stores the scout service' do
    sign_in_as users(:one)

    patch campaign_settings_url, params: {
      campaign: {
        name: @campaign.name,
        scout_service_name: 'Aslan Hierate Survey',
        scout_service_abbreviation: 'AHS'
      }
    }

    assert_redirected_to campaign_settings_url
    @campaign.reload

    assert_equal 'Aslan Hierate Survey', @campaign.scout_service_name
    assert_equal 'AHS', @campaign.scout_service_abbreviation
  end

  test 'update stores the nation multipliers' do
    sign_in_as users(:one)

    patch campaign_settings_url, params: {
      campaign: { name: @campaign.name, multiply_nations_on_five: '1', multiply_nations_on_six: '0' }
    }

    assert_redirected_to campaign_settings_url
    @campaign.reload
    assert @campaign.multiply_nations_on_five?
    assert_not @campaign.multiply_nations_on_six?
  end
end
