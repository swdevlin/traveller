# frozen_string_literal: true

require 'test_helper'

class StarmapEmbedsControllerTest < ActionDispatch::IntegrationTest
  SECRET = 'Referee secret 51877'

  # Reads under /api that the starmap does not make, or only makes for a referee who can edit, so the embed does not serve them.
  NOT_EMBEDDED = %w[
    stars/:id/orbit_map subsectors/:id parsecs parsecs/:id ships/:id star_systems/:id stellar_objects/:id
    stellar_objects/:id/moons stellar_objects/:id/planetoids map subsector_at rulebooks
  ].freeze

  # These answer the referee only.
  REFEREE_ONLY = %w[
    referee api/survey_overlays api/passenger_traffic api/freight_traffic api/mail_traffic
    api/star_systems/:id/passenger_traffic api/star_systems/:id/freight_traffic api/star_systems/:id/mail_traffic
    api/star_systems/:id/trade_goods/availability api/star_systems/:id/trade_goods/prices api/star_systems/:id/trade_synergies
  ].freeze

  setup do
    @campaign = campaigns(:one)
    @base = "/c/#{@campaign.slug}/starmap/embed"
    @body = stellar_objects(:moons_test_gas_giant)
    @system = @body.star_system
    @parsec = @system.parsec
  end

  test 'serves the campaign starmap pointed at the player endpoints' do
    get_page @base

    assert_response :success
    assert_equal @campaign.slug, flags['campaignSlug']
    assert_equal "#{@base}/api", flags['apiBaseUrl']
    assert_equal true, flags['embed']
    assert_equal false, flags['referee']
  end

  test 'the starting location carries over' do
    get_page @base, params: { cx: 12, cy: -7 }

    assert_equal [12, -7], flags['centerOn']
  end

  test 'opens stars and objects in windows only for a host that has them' do
    get_page @base
    assert_equal false, flags['opensHostViews']
    assert_nil flags['hostView']

    get_page @base, params: { windows: 1 }
    assert_equal true, flags['opensHostViews']
  end

  test 'a window of the host shows one star or object' do
    get_page @base, params: { windows: 1, view: 'star', ref: 'Ab', x: -111, y: 3 }
    assert_equal({ 'view' => 'star', 'ref' => 'Ab', 'x' => -111, 'y' => 3 }, flags['hostView'])

    get_page @base, params: { windows: 1, view: 'travel', ref: 'system', x: 2, y: 3 }
    assert_equal 'travel', flags['hostView']['view']

    get_page @base, params: { windows: 1, view: 'reference' }
    assert_equal 'reference', flags['hostView']['view']
    assert_equal false, flags['hostSearches']

    get_page @base, params: { windows: 1, view: 'reference', search: 'host' }
    assert_equal true, flags['hostSearches']

    get_page @base, params: { view: 'sector', ref: '1', x: 1, y: 1 }
    assert_nil flags['hostView']
  end

  test 'the normal starmap never opens windows of a host' do
    get_page "/c/#{@campaign.slug}/starmap", params: { windows: 1, view: 'star', ref: 'A', x: 1, y: 1 }

    assert_not flags.key?('opensHostViews')
    assert_not flags.key?('hostView')
  end

  test 'the host chooses the theme, not the cookie' do
    cookies[:theme] = 'vargr'

    get_page @base, params: { theme: 'zhodani' }
    assert_equal ['zhodani', true], flags.values_at('theme', 'themeIsLight')
    assert_select 'html[data-theme=zhodani]'

    [{}, { theme: 'nonsense' }].each do |params|
      get_page @base, params: params
      assert_equal ['dark', false], flags.values_at('theme', 'themeIsLight')
      assert_select 'html[data-theme=dark]'
    end
  end

  test 'the normal starmap keeps the theme of the cookie' do
    cookies[:theme] = 'vargr'
    get_page "/c/#{@campaign.slug}/starmap", params: { theme: 'zhodani' }

    assert_equal 'vargr', flags['theme']
  end

  test 'any site may frame the embed' do
    get_page @base

    assert_nil response.headers['X-Frame-Options']
    assert_nil response.headers['Content-Security-Policy']
  end

  test 'the normal starmap and other pages keep their framing protection' do
    ["/c/#{@campaign.slug}/starmap", '/session/new', "#{@base}/api/sectors"].each do |path|
      get_page path

      assert_equal 'SAMEORIGIN', response.headers['X-Frame-Options'], path
    end
  end

  test 'an unknown campaign is not found, in a page the host can show' do
    get '/c/no-such-campaign/starmap/embed'

    assert_response :not_found
    assert_nil response.headers['X-Frame-Options']

    get '/c/no-such-campaign/starmap/embed/api/sectors'
    assert_response :not_found
  end

  test 'the normal starmap still recognises its referee' do
    sign_in_as users(:one)
    get_page "/c/#{@campaign.slug}/starmap"

    assert_equal true, flags['referee']
    assert_equal false, flags['embed']
    assert_equal "/c/#{@campaign.slug}/api", flags['apiBaseUrl']
  end

  test 'the page is a player page for a signed-in referee, whatever the parameters say' do
    @system.update!(tag_names: [SECRET])
    sign_in_as users(:one)
    get_page @base, params: { embedded: false }

    assert_equal false, flags['referee']
    assert_equal [], flags['tagOptions']
    assert_not_includes response.body, SECRET
  end

  test 'without the API token everyone gets what an anonymous player gets from every endpoint' do
    plant_secrets
    anonymous = data_urls.index_with { |url| fetch(url) }
    anonymous.each { |url, body| assert_not_includes body, SECRET, url }

    # The secrets are there to find: the ordinary endpoints give them to the referee.
    sign_in_as users(:one)
    ordinary = data_urls.map { |url| fetch(url.sub('/starmap/embed', '')) }
    assert_operator ordinary.count { |body| body.include?(SECRET) }, :>=, 6

    [users(:one), users(:two)].each do |user|
      sign_in_as user
      anonymous.each do |url, body|
        assert_equal records(body), records(fetch(url)), "#{user.email_address} #{url}"
        assert_equal records(body), records(fetch(with_parameter(url, 'embedded=false'))), "parameter #{url}"
      end
    end
    sign_out

    ['wrong', 'undefined', ''].each do |token|
      anonymous.each { |url, body| assert_equal records(body), records(fetch(url, headers: bearer(token))), "#{token} #{url}" }
    end
  end

  test 'with the API token every endpoint answers as the API does' do
    plant_secrets
    embedded = data_urls.index_with { |url| fetch(url, headers: bearer) }

    assert_operator embedded.values.count { |body| body.include?(SECRET) }, :>=, 6
    embedded.each do |url, body|
      assert_equal records(fetch(url.sub('/starmap/embed', ''), headers: bearer)), records(body), url
    end
  end

  test 'the API token shows a system that players have not surveyed' do
    @system.update!(known: false, survey_index: 0)
    moons = "#{@base}/starmap/data/objects/#{@body.id}/moons"

    get moons
    assert_response :not_found
    get moons, headers: bearer
    assert_response :success
  end

  test 'gives the page what the referee needs for a good API token only' do
    @system.update!(tag_names: [SECRET])

    get "#{@base}/referee", headers: bearer
    assert_response :success
    assert_includes response.parsed_body['tag_options'], { 'code' => SECRET, 'name' => SECRET }

    get "#{@base}/referee", headers: bearer('wrong')
    assert_response :unauthorized
    assert_not_includes response.body, SECRET
  end

  test 'the reads for the referee only need the API token, not a session' do
    sign_in_as users(:one)

    REFEREE_ONLY.each do |path|
      url = "#{@base}/#{path.sub(':id', @system.id.to_s)}?direction=purchase"
      get url
      assert_response :unauthorized, url
      get url, headers: bearer
      assert_not_equal 401, response.status, url
    end
  end

  test 'asks for the API key only when the host says it has it, and never has it in the page' do
    get_page @base
    assert_equal false, flags['hostGivesKey']

    get_page @base, params: { referee: 'host' }, headers: bearer
    assert_equal true, flags['hostGivesKey']
    assert_equal false, flags['referee']
    assert_not_includes response.body, @campaign.api_token
  end

  test 'the embed has no route that writes' do
    embed_routes.each { |route| assert_equal 'GET', route.verb, route.path.spec.to_s }

    sign_in_as users(:one)
    assert_no_difference -> { JumpRoute.count } do
      post "#{@base}/api/route_plan/save", params: { system_ids: [1, 2] }, as: :json
      assert_response :not_found
      patch "#{@base}/api/star_systems/#{@system.id}", params: { known: true }, as: :json
      assert_response :not_found
      delete "#{@base}/api/jump_routes/1", as: :json
      assert_response :not_found
    end
  end

  test 'every embed route ignores the session' do
    assert_operator embed_routes.size, :>, 20
    embed_routes.each { |route| assert_equal true, route.defaults[:embedded], route.path.spec.to_s }
  end

  # The embed's reads are listed separately from the starmap's own, so one added to those would be missing here.
  test 'every starmap read is embedded or deliberately left out' do
    embedded = embed_routes.map { |route| spec(route).delete_prefix('starmap/embed/') }
    reads = campaign_routes.select { |route| route.verb == 'GET' && spec(route).start_with?('api/', 'starmap/data/') }
                           .map { |route| spec(route) }

    missing = reads - embedded - NOT_EMBEDDED.map { |path| "api/#{path}" }
    assert_empty missing, 'Add these to the starmap/embed routes if the starmap uses them, or to NOT_EMBEDDED'
  end

  private

  # The all-sectors raster is irrelevant here (and slow to build); point it at any existing file.
  def get_page(path, **options)
    generator = Struct.new(:output_path, :stale?).new(Rails.root.join('Gemfile'), false)
    stub_new(AllSectorsMapGenerator, generator) { get path, **options }
  end

  def flags
    JSON.parse(css_select('#root').first['data-starmap-flags'])
  end

  def bearer(token = @campaign.api_token) = { 'Authorization' => "Bearer #{token}" }

  def with_parameter(url, parameter) = "#{url}#{url.include?('?') ? '&' : '?'}#{parameter}"

  def fetch(url, headers: {})
    get url, headers: headers
    assert_response :success, url
    response.body
  end

  # Some of the lists come from the database in no particular order.
  def records(body)
    data = JSON.parse(body)
    data.is_a?(Array) ? data.sort_by(&:to_json) : data
  end

  def plant_secrets
    [@parsec.sector, @parsec.subsector, @system, @body, *Region.all].compact.each { |record| record.update!(tag_names: [SECRET]) }
    [@system, @body, @parsec.sector].each { |record| record.update!(referee_notes: SECRET) }
    @system.update!(known: true)
    JumpRoute.create!(name: SECRET, known: false, notes: SECRET)
    JumpLog.update_all(notes: SECRET)
  end

  def data_urls
    hex_x = @parsec.x % 32 + 1
    sector_x = @parsec.x.div(32)
    sector_y = (@parsec.y / 40.0).ceil
    area = "sx=#{sector_x}&sy=#{sector_y}"
    [
      "starmap/data/hex?#{area}&hx=#{hex_x}&hy=#{sector_y * 40 - @parsec.y + 1}",
      "starmap/data/objects/#{@body.id}", "starmap/data/objects/#{@body.id}/moons",
      'api/sectors', "api/regions?#{area}", 'api/regions?sx=1&sy=1', 'api/jumps', 'api/ships', 'api/star_systems?q=sys',
      "api/jump_route_links?#{area}", 'api/jump_routes', "api/rogues?#{area}", "api/map_labels?#{area}",
      "api/star_map?#{area}", 'api/search?q=system', 'api/travel_zones', 'api/rulebooks/search?q=jump'
    ].map { |path| "#{@base}/#{path}" }
  end

  def campaign_routes
    Rails.application.routes.routes.select { |route| route.path.spec.to_s.start_with?('/c/:campaign_slug/') }
  end

  def embed_routes = campaign_routes.select { |route| spec(route).start_with?('starmap/embed') }

  def spec(route) = route.path.spec.to_s.delete_prefix('/c/:campaign_slug/').delete_suffix('(.:format)')
end
