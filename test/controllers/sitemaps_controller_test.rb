require 'test_helper'

class SitemapsControllerTest < ActionDispatch::IntegrationTest
  test 'lists the public pages' do
    get sitemap_path

    assert_response :success
    assert_equal 'application/xml', response.media_type
    assert_includes response.body, "<loc>#{root_url}</loc>"
    assert_includes response.body, "<loc>#{subsector_generator_url}</loc>"
    assert_includes response.body, "<loc>#{help_page_url('subsector_build_specification')}</loc>"
  end
end
