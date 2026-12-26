require 'test_helper'

class Api::StellarObjectsControllerTest < ActionDispatch::IntegrationTest
  include BalkanisedWorldHelper

  setup do
    self.default_url_options = { campaign_slug: campaigns(:one).slug }
    @gas_giant = stellar_objects(:moons_test_gas_giant)
  end

  test 'referee sees all moons regardless of survey status' do
    sign_in_as users(:one)

    get api_stellar_object_moons_url(@gas_giant), as: :json

    assert_response :success
    assert_equal 2, response.parsed_body['count']
    assert_equal @gas_giant.diameter, response.parsed_body['parent_diameter_km']
  end

  test 'moons without an orbit sequence serialise it as an empty string' do
    sign_in_as users(:one)
    moon = @gas_giant.moons.first
    moon.update_column(:orbit_sequence, nil)

    get api_stellar_object_moons_url(@gas_giant), as: :json

    assert_response :success
    assert response.parsed_body['moons'].all? { |m| m['orbit_sequence'].is_a?(String) }
  end

  test 'star system detail lists the rings of each planet alongside its moons' do
    sign_in_as users(:one)
    Ring.create!(name: 'Ring', orbiting: @gas_giant, orbit: 0.9, data: { 'span' => 0.25 })

    get "/c/#{campaigns(:one).slug}/api/star_systems/#{@gas_giant.star_system_id}", as: :json

    assert_response :success
    giant = find_json_object(response.parsed_body, @gas_giant.id)
    assert_equal 2, giant['moons'].size
    assert_equal [{ 'name' => 'Ring', 'orbit' => 0.9, 'span' => 0.25 }],
                 giant['rings'].map { |r| r.slice('name', 'orbit', 'span') }
  end

  test 'moons route returns rings alongside moons in orbit order' do
    sign_in_as users(:one)
    Ring.create!(name: 'Ring', orbiting: @gas_giant, orbit: 0.9, data: { 'span' => 0.25 })

    get api_stellar_object_moons_url(@gas_giant), as: :json

    assert_response :success
    assert_equal 3, response.parsed_body['count']
    assert_equal [0.9], response.parsed_body['rings'].map { |r| r['orbit'] }
    assert_equal [0.25], response.parsed_body['rings'].map { |r| r['span'] }
    assert_equal 2, response.parsed_body['moons'].size
  end

  test 'player sees moons when the star system is known' do
    @gas_giant.star_system.update!(known: true)

    get api_stellar_object_moons_url(@gas_giant), as: :json

    assert_response :success
    assert_equal 2, response.parsed_body['count']
  end

  test 'player sees moons when the star system survey index is at least 10' do
    @gas_giant.star_system.update!(survey_index: 12)

    get api_stellar_object_moons_url(@gas_giant), as: :json

    assert_response :success
    assert_equal 2, response.parsed_body['count']
  end

  test 'player is denied when the star system is unknown and unsurveyed' do
    get api_stellar_object_moons_url(@gas_giant), as: :json

    assert_response :not_found
  end

  test 'significant_only filters out size 0/S moons' do
    @gas_giant.star_system.update!(known: true)

    get api_stellar_object_moons_url(@gas_giant, significant_only: 1), as: :json

    assert_response :success
    body = response.parsed_body
    assert_equal 1, body['count']
    assert_equal 'Significant Moon', body['moons'].first['name']
  end

  test 'significant_only=false does not filter moons' do
    @gas_giant.star_system.update!(known: true)

    get api_stellar_object_moons_url(@gas_giant, significant_only: 'false'), as: :json

    assert_response :success
    assert_operator response.parsed_body['count'], :>, 1
  end

  test 'significant_only rejects values that are not boolean' do
    get api_stellar_object_moons_url(@gas_giant, significant_only: 'betty'), as: :json

    assert_response :bad_request
  end

  test 'returns 404 for a stellar object that does not exist' do
    get api_stellar_object_moons_url(999_999), as: :json

    assert_response :not_found
  end

  test 'referee sees the planetoids associated with a belt, largest first' do
    sign_in_as users(:one)

    get api_stellar_object_planetoids_url(stellar_objects(:planetoids_test_belt)), as: :json

    assert_response :success
    body = response.parsed_body
    assert_equal 2, body['count']
    assert_equal 'Significant Rock', body['planetoids'].first['name']
    assert_equal 13, body['planetoids'].first['orbit_type']
    assert_equal stellar_objects(:planetoids_test_belt).id, body['planetoids'].first['planetoid_belt_id']
  end

  test 'a planetoid belt reports how many planetoids it has' do
    sign_in_as users(:one)

    get "/c/#{campaigns(:one).slug}/api/stellar_objects/#{stellar_objects(:planetoids_test_belt).id}", as: :json

    assert_response :success
    assert_equal 2, response.parsed_body['planetoid_count']
  end

  test 'a world with starport capacity returns it as a flat snake_case object' do
    sign_in_as users(:one)
    belt = stellar_objects(:planetoids_test_belt)
    belt.update_column(:data, (belt.data || {}).merge(
      'starport_capacity' => { 'hasHighport' => true, 'highport' => 2_020_000, 'downport' => 808_000,
                               'internalBayCapacity' => 202_000, 'shipyardCapability' => 'smallCraft',
                               'shipyardBuildCapacity' => nil, 'annualShipyardOutput' => nil }
    ))

    get "/c/#{campaigns(:one).slug}/api/stellar_objects/#{belt.id}", as: :json

    assert_response :success
    capacity = response.parsed_body['starport_capacity']
    assert_equal true, capacity['has_highport']
    assert_equal 2_020_000, capacity['highport']
    assert_equal 808_000, capacity['downport']
    assert_equal 202_000, capacity['internal_bay_capacity']
    assert_equal 'smallCraft', capacity['shipyard_capability']
    assert_nil capacity['shipyard_build_capacity']
  end

  test 'a world without starport capacity data has no capacity value' do
    sign_in_as users(:one)

    get "/c/#{campaigns(:one).slug}/api/stellar_objects/#{stellar_objects(:planetoids_test_belt).id}", as: :json

    assert_response :success
    assert_nil response.parsed_body['starport_capacity']
  end

  test 'planetoids significant_only filters out size 0/S planetoids' do
    sign_in_as users(:one)

    get api_stellar_object_planetoids_url(stellar_objects(:planetoids_test_belt), significant_only: 1), as: :json

    assert_response :success
    body = response.parsed_body
    assert_equal 1, body['count']
    assert_equal 'Significant Rock', body['planetoids'].first['name']
  end

  test 'planetoids is not found for something that is not a planetoid belt' do
    sign_in_as users(:one)

    get api_stellar_object_planetoids_url(@gas_giant), as: :json

    assert_response :not_found
  end

  test 'player is denied planetoids when the star system is unknown and unsurveyed' do
    get api_stellar_object_planetoids_url(stellar_objects(:planetoids_test_belt)), as: :json

    assert_response :not_found
  end

  test 'referee sees city names on the stellar object json' do
    sign_in_as users(:one)
    planet = stellar_objects(:cities_test_planet)

    get api_stellar_object_cities_url(planet).sub(%r{/cities\z}, ''), as: :json

    assert_response :success
    body = response.parsed_body
    assert_equal 2, body['city_count']
    assert_equal ['Landing', 'City 2'], body['population']['cities'].pluck('name')
    assert_equal 900_000, body['population']['cities'].first['population']
    assert_not body['population'].key?('major_city_populations')
  end

  test 'tidal lock target type is null when unlocked and the target type when locked' do
    sign_in_as users(:one)
    planet = stellar_objects(:cities_test_planet)
    show_url = api_stellar_object_cities_url(planet).sub(%r{/cities\z}, '')

    get show_url, as: :json
    assert response.parsed_body.key?('tidal_lock_target_type')
    assert_nil response.parsed_body['tidal_lock_target_type']

    planet.update_column(:tidal_lock_target_id, @gas_giant.id)
    get show_url, as: :json
    assert_equal 'GasGiant', response.parsed_body['tidal_lock_target_type']
    assert_equal @gas_giant.display_name, response.parsed_body['tidal_lock_target_name']
    assert_equal '1:1 lock', response.parsed_body['tidal_effect']
  end

  test 'map url is null without a map and signed once one exists' do
    sign_in_as users(:one)
    planet = stellar_objects(:cities_test_planet)
    show_url = api_stellar_object_cities_url(planet).sub(%r{/cities\z}, '')

    get show_url, as: :json
    assert response.parsed_body.key?('map_url')
    assert_nil response.parsed_body['map_url']

    planet.store_map(SAMPLE_SVG)
    get show_url, as: :json
    body = response.parsed_body
    token = campaigns(:one).token_for(map_stellar_object_path(planet))
    assert_match(%r{/stellar_objects/#{planet.id}/map\?token=#{token}\z}, body['map_url'])
  end

  test 'referee sees cities ordered by population, with a positional label when unnamed' do
    sign_in_as users(:one)
    planet = stellar_objects(:cities_test_planet)

    get api_stellar_object_cities_url(planet), as: :json

    assert_response :success
    body = response.parsed_body
    assert_equal 2, body['count']
    assert_equal 'Landing', body['cities'].first['name']
    assert_equal 'Arcology, sealed city', body['cities'].first['type_label']
    assert_equal 'World capital', body['cities'].first['capital_label']
    assert_equal 900_000, body['cities'].first['population']
    assert_equal 'City 2', body['cities'].second['name']
    assert_nil body['cities'].second['type_label']
    assert_nil body['cities'].second['capital_label']
  end

  test 'player is denied cities when the star system is unknown and unsurveyed' do
    get api_stellar_object_cities_url(stellar_objects(:cities_test_planet)), as: :json

    assert_response :not_found
  end

  test 'returns 404 for cities on a stellar object without cities' do
    sign_in_as users(:one)

    get api_stellar_object_cities_url(@gas_giant), as: :json

    assert_response :not_found
  end

  test 'referee sees the nations of a faction, largest first, a page at a time' do
    sign_in_as users(:one)
    world = import_factions(balkanise, nations_in_first: 12)

    get api_stellar_object_faction_nations_url(world, designation: 'I'), as: :json

    assert_response :success
    body = response.parsed_body
    assert_equal [12, 1, 2], body.values_at('count', 'page', 'pages')
    assert_equal 10, body['nations'].size
    assert_equal 'I.I', body['nations'].first['designation']
    assert_equal 9, body['nations'].first['tech_level']
    assert_equal false, body['nations'].first['hosts_starport']

    get api_stellar_object_faction_nations_url(world, designation: 'I', page: 2), as: :json

    assert_equal 2, response.parsed_body['nations'].size
  end

  test 'nations name the national capital and the starport host' do
    sign_in_as users(:one)
    world = import_factions(balkanise)
    city = world.cities.create!(name: 'Port Royal', population: 10_000)
    nation = bloc(world, 2).nations.first
    city.update!(faction: nation, capital_designation: FactionImporter::NATIONAL_CAPITAL)

    get api_stellar_object_faction_nations_url(world, designation: 'II'), as: :json

    row = response.parsed_body['nations'].sole
    assert_equal 'Port Royal', row['capital']
    assert_equal true, row['hosts_starport']
  end

  test 'returns 404 for nations of a faction the world does not have' do
    sign_in_as users(:one)
    world = import_factions(balkanise)

    get api_stellar_object_faction_nations_url(world, designation: 'IX'), as: :json

    assert_response :not_found
  end

  test 'returns 404 for nations on a stellar object without factions' do
    sign_in_as users(:one)

    get api_stellar_object_faction_nations_url(@gas_giant, designation: 'I'), as: :json

    assert_response :not_found
  end

  test 'star system detail serves survey and classified records to the referee' do
    sign_in_as users(:one)
    star_system = records_fixture

    get "/c/#{campaigns(:one).slug}/api/star_systems/#{star_system.id}", as: :json

    assert_response :success
    body = response.parsed_body
    assert_equal 'System survey', body['survey_records']
    assert_equal 'System classified', body['classified_records']
    assert_equal 'Star survey', body['primary_star']['survey_records']
    assert_equal 'Star classified', body['primary_star']['classified_records']
    giant = find_json_object(body, @gas_giant.id)
    assert_equal 'Giant survey', giant['survey_records']
    assert_equal 'Giant classified', giant['classified_records']
  end

  test 'star system detail serves only survey records to players' do
    star_system = records_fixture

    get "/c/#{campaigns(:one).slug}/api/star_systems/#{star_system.id}", as: :json

    assert_response :success
    body = response.parsed_body
    assert_equal 'System survey', body['survey_records']
    assert_not body.key?('classified_records')
    assert_equal 'Star survey', body['primary_star']['survey_records']
    assert_not body['primary_star'].key?('classified_records')
    giant = find_json_object(body, @gas_giant.id)
    assert_equal 'Giant survey', giant['survey_records']
    assert_not giant.key?('classified_records')
  end

  test 'star system detail withholds all records for a system players cannot see' do
    star_system = records_fixture
    star_system.update!(known: false, survey_index: 0)

    get "/c/#{campaigns(:one).slug}/api/star_systems/#{star_system.id}", as: :json

    assert_response :success
    assert_nil response.parsed_body['survey_records']
    assert_not response.parsed_body.key?('classified_records')
  end

  test 'stellar object show serves classified records only to the referee' do
    records_fixture

    get "/c/#{campaigns(:one).slug}/api/stellar_objects/#{@gas_giant.id}", as: :json
    assert_equal 'Giant survey', response.parsed_body['survey_records']
    assert_not response.parsed_body.key?('classified_records')
    assert_not response.parsed_body.key?('classified_records_html')

    sign_in_as users(:one)
    get "/c/#{campaigns(:one).slug}/api/stellar_objects/#{@gas_giant.id}", as: :json
    assert_equal 'Giant survey', response.parsed_body['survey_records']
    assert_equal 'Giant classified', response.parsed_body['classified_records']
    assert_includes response.parsed_body['survey_records_html'], 'Giant survey'
    assert_includes response.parsed_body['classified_records_html'], 'Giant classified'
  end

  private

  def records_fixture
    star_system = @gas_giant.star_system
    star_system.update!(player_notes: 'System survey', referee_notes: 'System classified', known: true)
    star_system.primary_star.update!(player_notes: 'Star survey', referee_notes: 'Star classified')
    @gas_giant.update!(player_notes: 'Giant survey', referee_notes: 'Giant classified')
    star_system
  end

  def find_json_object(node, id)
    case node
    when Hash
      return node if node['id'] == id && node.key?('rings')

      node.each_value do |value|
        found = find_json_object(value, id)
        return found if found
      end
      nil
    when Array
      node.each do |value|
        found = find_json_object(value, id)
        return found if found
      end
      nil
    end
  end
end
