require 'test_helper'

class FactionImporterTest < ActiveSupport::TestCase
  include BalkanisedWorldHelper

  setup { @world = balkanise }

  test 'imports factions, nations and relationships' do
    import_factions(@world)
    first = bloc(@world, 1)

    assert_equal [1_200_000, 'G', 11, 'R'], [first.population, first.strength, first.government_code, first.government_executive]
    assert_equal [4, 10, 8], [first.law_level_code, first.tech_level_code, first.low_common_tech_level]
    assert_equal [10, 0], [first.tech_level_land, first.tech_level_space]
    assert_equal 4000.5, first.per_capita_gwp
    assert_equal 2, first.nations.count
    assert_equal 'II.I', @world.starport_nation.designation
    assert_equal ['I+II=6'], FactionRelationship.all.map(&:profile)
  end

  test 'places cities by position and makes the largest of each nation its capital' do
    largest, second, third = @world.cities.largest_first.to_a
    import_factions(@world)

    assert_equal %w[II.I I.I I.I], [largest, second, third].map { |city| city.reload.faction.designation }
    assert_equal ['Cn', 'Cn', nil], [largest, second, third].map(&:capital_designation)
  end

  test 'keeps a capital designation a city already has' do
    largest = @world.cities.largest_first.first
    largest.update!(capital_designation: 'Cw')
    import_factions(@world)

    assert_equal 'Cw', largest.reload.capital_designation
  end

  test 'names nations in the language given, and leaves factions unnamed' do
    FactionImporter.new(@world.id, language: WordGenerator.languages.first.to_s).replace!(balkanisation_payload)

    assert @world.nations.all? { |nation| nation.name.present? }
    assert @world.blocs.all? { |faction| faction.name.nil? }
  end

  test 'replaces the factions there were, and a world that is not balkanised has none' do
    import_factions(@world)
    import_factions(@world)
    assert_equal 2, @world.blocs.count

    FactionImporter.new(@world.id).replace!(nil)
    assert_equal 0, @world.factions.count
  end

  test 'loads a world with hundreds of nations in a fixed number of queries' do
    import_factions(@world, nations_in_first: 400)
    queries = 0
    count = ->(*, payload) { queries += 1 unless payload[:name] == 'SCHEMA' }

    ActiveSupport::Notifications.subscribed(count, 'sql.active_record') do
      world = BalkanisedWorld.new(@world)
      world.blocs.each do |faction|
        faction.hosts_starport?
        world.nations_of(faction).each { |nation| [nation.designation, nation.law_level_code, nation.population_share] }
      end
      assert_equal 10, world.largest_nations_of(world.blocs.first).size
      world.relationships.map(&:profile)
    end

    assert_equal 2, queries
  end

  test 'a system import brings in the factions of planets and moons, and re-importing replaces them' do
    data = JSON.parse(file_fixture('star_system_import_cities.json').read)
    planet = data['primaryStar']['stellarObjects'].find { |body| body['orbitSequence'] == 'A I' }
    planet['balkanisation'] = balkanisation_payload
    planet['moons'].first['balkanisation'] = balkanisation_payload

    system = StarSystemImporter.new.import!(parsecs(:one), data)
    worlds = StellarObject.where(star_system_id: system.id, orbit_sequence: ['A I', 'A I m1'])
    assert_equal [2, 2], worlds.map { |world| world.factions.blocs.count }
    assert_equal 3, worlds.find { |world| world.orbit_sequence == 'A I' }.cities.where.not(faction_id: nil).count

    StarSystemImporter.new.reimport!(system, data)
    assert_equal 4, Faction.blocs.count
  end

  test 'a system import works without the balkanisation key' do
    data = JSON.parse(file_fixture('star_system_import_cities.json').read)

    assert_no_difference('Faction.count') { StarSystemImporter.new.import!(parsecs(:one), data) }
  end

  test 'assigning social characteristics replaces the factions of the new main world' do
    planet = balkanise(stellar_objects(:planet_near_primary))
    planet.update_columns(orbit_sequence: 'A IX')
    value = { 'world' => { 'orbitSequence' => 'A IX', 'government' => { 'code' => 7 }, 'balkanisation' => balkanisation_payload } }
    service = Object.new
    service.define_singleton_method(:assign_social_characteristics) { |_| GeneratorService::Result.new(value: value) }

    assert SocialCharacteristicsAssigner.new(planet.orbiting.star_system, service).assign({}).success?
    assert_equal 2, planet.blocs.count
  end
end
