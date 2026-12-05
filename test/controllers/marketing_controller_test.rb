require 'test_helper'

class MarketingControllerTest < ActionDispatch::IntegrationTest
  test 'home page has a search description and social preview tags' do
    get root_path

    assert_response :success
    assert_select 'title', /Traveller Subsector Generator/
    assert_select 'meta[name=description][content*=?]', 'Traveller subsectors'
    assert_select 'link[rel=canonical][href=?]', root_url
    assert_select 'meta[property="og:image"]'
    assert_select 'script[type="application/ld+json"]'
  end

  test 'subsector generator page is public' do
    get subsector_generator_path

    assert_response :success
    assert_select 'h1', 'Traveller Subsector Generator'
    assert_select 'meta[name=description]'
    assert_select 'link[rel=canonical][href=?]', subsector_generator_url
    assert_select 'meta[property="og:image"][content$=?]', '/images/marketing-subsector-map.png'
  end

  test 'pages without a description have no search description tags' do
    get help_path

    assert_response :success
    assert_select 'meta[name=description]', count: 0
  end
end
