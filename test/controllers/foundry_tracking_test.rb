# frozen_string_literal: true

require 'test_helper'

# What is recorded for the Foundry VTT module (the FoundryClient concern).
class FoundryTrackingTest < ActionDispatch::IntegrationTest
  FOUNDRY = BROWSER_HEADERS.merge('X-MTU-Client' => 'foundry/2.0').freeze

  setup do
    @campaign = campaigns(:one)
    @base = "/c/#{@campaign.slug}"
    @system = star_systems(:in_one)
    @token = { 'Authorization' => "Bearer #{@campaign.api_token}" }
  end

  test 'an import and a refresh are told apart' do
    assert_equal ['Imported to Foundry'], events_from { fetch_system('import') }
    assert_equal({ 'campaign_id' => @campaign.id, 'content' => 'star_system', 'record_id' => @system.id,
                   'client' => 'foundry', 'client_version' => '2.0' }, Ahoy::Event.last.properties)

    assert_equal ['Refreshed in Foundry'], events_from { fetch_system('refresh') }
  end

  test 'a subsector import counts once, not once for each of its star systems' do
    names = events_from do
      get "#{@base}/api/subsectors/#{subsectors(:subsector_1_1).id}", headers: FOUNDRY.merge('X-MTU-Action' => 'import')
      get "#{@base}/api/star_systems/#{@system.id}", headers: FOUNDRY
    end

    assert_equal ['Imported to Foundry'], names
    assert_equal 'subsector', Ahoy::Event.last.properties['content']
  end

  test 'nothing is recorded for a failed fetch, another client or a malformed header' do
    names = events_from do
      get "#{@base}/api/star_systems/0", headers: FOUNDRY.merge('X-MTU-Action' => 'import')
      fetch_system('import', 'X-MTU-Client' => nil)
      fetch_system('import', 'X-MTU-Client' => 'foundry/<script>')
      fetch_system('delete')
    end

    assert_empty names
  end

  test 'a refresh answered from the cache is still counted' do
    fetch_system('refresh')
    names = events_from { fetch_system('refresh', 'If-None-Match' => response.headers['ETag']) }

    assert_response :not_modified
    assert_equal ['Refreshed in Foundry'], names
  end

  test 'a search says who made it and is not a page view' do
    search = "#{@base}/api/rulebooks/search"

    assert_equal ['Searched rules'], events_from { get search, params: { q: 'zzzz' }, headers: FOUNDRY.merge(@token) }
    assert_equal [true, 'foundry', '2.0', 0], Ahoy::Event.last.properties.values_at('referee', 'client', 'client_version', 'result_count')

    assert_equal ['Searched rules'], events_from { get "#{@base}/starmap/embed/api/rulebooks/search", params: { q: 'zzzz' }, headers: BROWSER_HEADERS }
    assert_equal [false, 'foundry', nil], Ahoy::Event.last.properties.values_at('referee', 'client', 'client_version')
  end

  test 'a search on MTU itself is not marked as Foundry' do
    get "#{@base}/api/rulebooks/search", params: { q: 'zzzz' }, headers: BROWSER_HEADERS

    assert_nil Ahoy::Event.find_by!(name: 'Searched rules').properties['client']
  end

  test 'an object window is recorded with the type of the object' do
    types = { moons_test_gas_giant: 'GasGiant', moons_test_significant_moon: 'Moon', planetoids_test_belt: 'PlanetoidBelt' }
    types.each do |name, type|
      open_starmap 'starmap/embed', view: 'object', ref: stellar_objects(name).id
      assert_equal ['object', type], Ahoy::Event.last.properties.values_at('view', 'object_type')
    end

    ['0', '', 'x', '9' * 30].each do |ref|
      open_starmap 'starmap/embed', view: 'object', ref: ref
      assert_response :success
      assert_equal ['object', nil], Ahoy::Event.last.properties.values_at('view', 'object_type')
    end

    # A star's ref is its place in the system, not an id.
    open_starmap 'starmap/embed', view: 'star', ref: 'A'
    assert_equal ['star', nil], Ahoy::Event.last.properties.values_at('view', 'object_type')
  end

  test 'the embedded starmap and its windows are counted apart from the starmap and from page views' do
    assert_equal ['Opened Foundry starmap'], events_from { open_starmap 'starmap/embed' }
    assert_equal ['Opened Foundry window'], events_from { open_starmap 'starmap/embed', view: 'reference' }
    assert_equal 'reference', Ahoy::Event.last.properties['view']
    assert_equal ['Used starmap'], events_from { open_starmap 'starmap' }
  end

  private

  def open_starmap(path, **params)
    generator = Struct.new(:output_path, :stale?).new(Rails.root.join('Gemfile'), false)
    stub_new(AllSectorsMapGenerator, generator) { get "#{@base}/#{path}", params: params, headers: BROWSER_HEADERS }
  end

  def fetch_system(action, headers = {})
    get "#{@base}/api/star_systems/#{@system.id}", headers: FOUNDRY.merge('X-MTU-Action' => action, **headers).compact
  end

  def events_from
    last_id = Ahoy::Event.maximum(:id).to_i
    yield
    Ahoy::Event.where('id > ?', last_id).order(:id).pluck(:name)
  end
end
