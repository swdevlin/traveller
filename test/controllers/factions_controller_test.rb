require 'test_helper'

class FactionsControllerTest < AuthenticatedIntegrationTest
  include BalkanisedWorldHelper

  setup do
    @world = balkanise
    @factions_url = "#{Rails.application.config.x.generator_service}/factions"
  end

  test 'generates factions for a world without any' do
    @world.update!(government_judicial: 'R')
    request = stub_request(:post, @factions_url)
              .to_return(status: 200, body: { balkanisation: balkanisation_payload }.to_json)

    assert_difference('Faction.blocs.count', 2) { post generate_stellar_object_factions_url(@world) }

    assert_requested(request)
    assert_redirected_to stellar_object_url(@world)
    assert_nil @world.reload.government_judicial
    assert_equal 9, @world.law_level_code
    assert_equal 3, @world.cities.where.not(faction_id: nil).count
  end

  test 'does not generate factions over those a world has' do
    import_factions(@world)

    assert_no_difference('Faction.count') { post generate_stellar_object_factions_url(@world) }
    assert_not_requested(:post, @factions_url)
  end

  test 'says what is missing before factions can be generated' do
    @world.update!(census_population: nil)
    post generate_stellar_object_factions_url(@world)

    assert_match 'census population', flash[:alert]
    assert_not_requested(:post, @factions_url)
  end

  test 'passes on the reason the generator gives for refusing' do
    stub_request(:post, @factions_url).to_return(status: 400, body: { error: 'planet.size is wrong' }.to_json)
    post generate_stellar_object_factions_url(@world)

    assert_match 'planet.size is wrong', flash[:alert]
  end

  test 'reports a generator that cannot be reached' do
    stub_request(:post, @factions_url).to_timeout
    post generate_stellar_object_factions_url(@world)

    assert_equal 'Cannot generate factions at this time.', flash[:alert]
  end

  test 'shows the world, a faction and a nation' do
    import_factions(@world, nations_in_first: 25)
    bloc(@world, 2).nations.first.update!(name: 'Zenobia')
    Government.find_or_create_by!(code: 7) { |government| government.government_type = 'Balkanisation' }

    get stellar_object_url(@world)
    assert_response :success
    assert_match 'Zenobia', response.body
    assert_match 'I+II=6', response.body

    get faction_url(bloc(@world, 1), nations_page: 2)
    assert_response :success
    assert_match 'I.XXI', response.body

    get faction_url(@world.starport_nation)
    assert_response :success
  end

  test 'offers to generate factions when there are none' do
    Government.find_or_create_by!(code: 7) { |government| government.government_type = 'Balkanisation' }
    get stellar_object_url(@world)

    assert_match 'Generate factions', response.body
  end

  test 'creates a faction and a nation in it' do
    post stellar_object_factions_url(@world), params: { faction: { name: 'The League', population: 10, government_code: 1 } }, as: :turbo_stream
    assert_response :success
    faction = @world.blocs.last

    post stellar_object_factions_url(@world, parent_id: faction.id), params: { faction: { name: 'Zenobia', population: 10 } }, as: :turbo_stream
    assert_response :success
    assert_equal ['Zenobia'], faction.nations.pluck(:name)
  end

  test 'shows errors under the fields' do
    post stellar_object_factions_url(@world), params: { faction: { population: '' } }, as: :turbo_stream

    assert_response :unprocessable_entity
    assert_match 'is not a number', response.body
  end

  test 'updates a faction but not the law of one that hosts the starport' do
    import_factions(@world)
    patch faction_url(bloc(@world, 1)), params: { faction: { name: 'The League', law_level_code: 2 } }, as: :turbo_stream
    patch faction_url(bloc(@world, 2)), params: { faction: { name: 'The Union', law_level_code: 2 } }, as: :turbo_stream

    assert_equal ['The League', 2], [bloc(@world, 1).name, bloc(@world, 1).law_level_code]
    assert_equal ['The Union', 9], [bloc(@world, 2).name, bloc(@world, 2).law_level_code]
  end

  test 'moves the starport' do
    import_factions(@world)
    nation = bloc(@world, 1).nations.in_order.first
    patch host_starport_faction_url(nation)

    assert_redirected_to faction_url(nation)
    assert_equal nation, StellarObject.find(@world.id).starport_nation
  end

  test 'deletes a faction with its nations' do
    import_factions(@world)

    assert_difference('Faction.count', -3) { delete faction_url(bloc(@world, 1)), as: :turbo_stream }
  end

  test 'is for the referee only' do
    import_factions(@world)
    sign_in_as users(:two)
    get faction_url(bloc(@world, 1))

    assert_response :forbidden
  end

  test 'places a city in a nation' do
    import_factions(@world)
    city = @world.cities.first
    get edit_city_url(city)
    assert_match 'Search nations', response.body

    patch city_url(city), params: { city: { faction_id: @world.starport_nation.id } }, as: :turbo_stream
    assert_equal @world.starport_nation, city.reload.faction
  end

  test 'the API lists the largest nations, and referee notes only for the referee' do
    import_factions(@world, nations_in_first: 12)
    bloc(@world, 1).update!(player_notes: 'Open', referee_notes: 'Secret')

    get stellar_object_url(@world, format: :json)
    government = response.parsed_body['government']
    faction = government['factions'].first
    assert_equal [12, 10], [faction['nation_count'], faction['nations'].size]
    assert_equal 'II.I', government['starport_nation']
    assert_equal 'Secret', faction['classified_records']
    assert_equal ['I+II=6'], government['relationships'].pluck('profile')
  end

  test 'the API gives a faction the detail a world has' do
    import_factions(@world)
    LawLevel.find_or_create_by!(code: 4) { |law| law.weapons = 'Light assault weapons' }

    get stellar_object_url(@world, format: :json)
    faction = response.parsed_body['government']['factions'].first
    assert_equal({ 'label' => 'Judicial', 'code' => 'M', 'description' => 'Multiple Councils' }, faction['government']['structure']['judicial'])
    assert_equal 4, faction['law_level']['sub_classifications']['weapons_and_armour']['code']
    assert_equal 10, faction['tech_level']['land']['code']
    assert_equal ['Diversity'], faction['culture']['traits'].pluck('label')
    assert_equal [6, 1_200_000, 2], faction['population'].values_at('code', 'count', 'major_cities')
    assert_equal ['I.I'], faction['population']['cities'].pluck('nation').uniq
  end

  test 'a faction has the tabs of a world, and its rows open it' do
    import_factions(@world)
    Government.find_or_create_by!(code: 7) { |government| government.government_type = 'Balkanisation' }
    faction = bloc(@world, 1)

    get stellar_object_url(@world)
    assert_select "tr[data-controller='row-link'][data-row-link-url-value='#{faction_path(faction)}']"

    get faction_url(faction)
    %w[population government law_level tech_level].each { |tab| assert_select "[data-tabs-target='panel'][data-tab='#{tab}']" }
    assert_select "[data-tab='population'] .uwp-tab-code", text: '6'
    assert_select "[data-tab='population'] td", text: @world.cities.largest_first.second.name
  end
end
