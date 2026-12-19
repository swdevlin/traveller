# frozen_string_literal: true

require 'test_helper'
require 'json'

class StarSystemImporterTest < ActiveSupport::TestCase
  def setup
    super
    @importer = StarSystemImporter.new
    @parsec = parsecs(:one)
  end

  test 'star system belongs to parsec' do
    star_system = nil

    # Stars are now StellarObjects, so both counts increase
    assert_difference('StellarObject.count', 2) do
      assert_difference('Star.count', 2) do
        assert_difference('StarSystem.count', 1) do
          data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_minimal.json')))
          star_system = @importer.import!(@parsec, data)
        end
      end
    end

    assert_equal @parsec, star_system.parsec
    assert_equal 'Kiusah', star_system.name
  end

  def languages_used_for_import(allegiance_language:, **options)
    allegiance = allegiances(:one)
    allegiance.update!(language: allegiance_language)
    data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_minimal.json')))
    data['allegiance'] = allegiance.code

    used = []
    singleton = WordGenerator.singleton_class
    singleton.send(:alias_method, :__original_new, :new)
    singleton.send(:define_method, :new) do |language:, **|
      used << language
      Struct.new(:generate).new('Generated')
    end

    begin
      @importer.import!(@parsec, data, **options)
    ensure
      singleton.send(:alias_method, :new, :__original_new)
      singleton.send(:remove_method, :__original_new)
    end
    used.uniq
  end

  test 'system name uses the allegiance language when none is configured' do
    used = languages_used_for_import(allegiance_language: 'korean', campaign: campaigns(:one),
                                     inherited_language: 'aslan')
    assert_equal [:korean].map(&:to_sym), used.map(&:to_sym)
  end

  test 'configured system language overrides the allegiance language' do
    used = languages_used_for_import(allegiance_language: 'korean', system_language: 'japanese')
    assert_equal [:japanese], used.map(&:to_sym)
  end

  test 'configured subsector language overrides the allegiance language' do
    used = languages_used_for_import(allegiance_language: 'korean', subsector_language: 'hindi')
    assert_equal [:hindi], used.map(&:to_sym)
  end

  test 'allegiance language overrides the inherited subsector language' do
    used = languages_used_for_import(allegiance_language: 'korean', inherited_language: 'aslan')
    assert_equal [:korean], used.map(&:to_sym)
  end

  test 'every stellar object in a star system points to the star system' do
    data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_minimal.json')))
    star_system = @importer.import!(@parsec, data)

    # Only stars in the minimal file
    assert_equal 0, star_system.stellar_objects.count
    assert_equal 2, star_system.stars.count

    primary = star_system.stars.where(orbiting_id: nil).sole
    orbiters = star_system.stellar_objects.where.not(id: primary.id)

    assert_equal 0, orbiters.count

    orbiters.each do |so|
      assert_equal star_system, so.star_system
      assert_equal primary, so.orbiting
    end
  end

  test 'nested stellar object orbits parent star, not primary star' do
    data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_nested.json')))
    star_system = @importer.import!(@parsec, data)

    # Every object in the star system points to the star system
    assert_equal 2, star_system.stellar_objects.count
    assert_equal 2, star_system.stars.count

    primary = star_system.stars.where(orbiting_id: nil).sole
    secondary = Star.where(orbiting: primary).sole

    assert_equal 1, primary.stellar_objects.count
    assert_equal 1, secondary.stellar_objects.count
  end

  test 'companion added' do
    star_system = nil

    # Stars are now StellarObjects, so both counts increase
    assert_difference('StellarObject.count', 3) do
      assert_difference('Star.count', 3) do
        data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_companion.json')))
        star_system = @importer.import!(@parsec, data)
      end
    end

    primary = star_system.primary_star
    assert primary.companion.present?
    assert_equal primary.companion.orbiting, primary
  end

  test 'hydrographics are stored in the generator layout' do
    data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_nested.json')))
    star_system = @importer.import!(@parsec, data)

    world = StellarObject.where(star_system_id: star_system.id).find_by!(orbit_sequence: 'Aa VI')
    assert_equal({ 'roll' => 6, 'description' => 'Slightly Skewed',
                   'effect' => 'Roughly 60-70% of surface coverage is in major bodies' },
                 world.data.dig('hydrographics', 'distribution'))
    assert_equal 'ocean', world.data.dig('hydrographics', 'geography')
  end

  test 'a dry world is stored with no distribution or geography' do
    data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_moon_main_world.json')))
    star_system = @importer.import!(@parsec, data)

    hydrographics = star_system.main_world.data['hydrographics']
    assert_equal 0, hydrographics['code']
    assert hydrographics.key?('distribution')
    assert_nil hydrographics['distribution']
    assert_nil hydrographics['geography']
  end

  test 'moon is set as main world when mainWorldOrbitSequence matches a moon' do
    data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_moon_main_world.json')))
    star_system = @importer.import!(@parsec, data)

    assert_not_nil star_system.main_world, 'Expected main_world to be set'
    assert_instance_of Moon, star_system.main_world
    assert_equal 'A I m1', star_system.main_world.orbit_sequence
    assert_equal 'B100477-C', star_system.main_world.uwp
  end

  test 'rings are imported as rings, not moons, and have no orbit sequence' do
    data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_moon_main_world.json')))
    gas_giant_data = data.dig('primaryStar', 'stellarObjects').first
    gas_giant_data['rings'] = [{ 'orbit' => 0.9, 'span' => 0.25 }, { 'orbit' => 100.0, 'span' => 0.1 }]

    star_system = @importer.import!(@parsec, data)
    gas_giant = star_system.stellar_objects.find_by!(type: 'GasGiant')
    list = gas_giant.moons_and_rings.to_a

    assert_equal [0.9, 100.0], gas_giant.rings.order(:orbit).map(&:orbit)
    assert_equal [0.25, 0.1], gas_giant.rings.order(:orbit).map(&:span)
    assert_equal list.map(&:orbit), list.map(&:orbit).sort
    assert_equal [nil, nil], gas_giant.rings.map(&:orbit_sequence)
    assert_equal 1, gas_giant.moons.count
    assert_nil gas_giant.rings.first.name
  end

  test 'facilities assigned from generator response bases when config_bases is not given' do
    data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_minimal.json')))
    data['bases'] = [facilities(:one).code]
    star_system = @importer.import!(@parsec, data)

    assert_equal [facilities(:one).code], star_system.facilities.pluck(:code)
  end

  test 'config_bases takes precedence over generator response bases' do
    data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_minimal.json')))
    data['bases'] = [facilities(:one).code]
    star_system = @importer.import!(@parsec, data, config_bases: [facilities(:two).code])

    assert_equal [facilities(:two).code], star_system.facilities.pluck(:code)
  end

  test 'empty config_bases overrides generator response bases with no facilities' do
    data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_minimal.json')))
    data['bases'] = [facilities(:one).code]
    star_system = @importer.import!(@parsec, data, config_bases: [])

    assert_empty star_system.facilities
  end

  test 'unknown facility codes are silently skipped' do
    data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_minimal.json')))
    star_system = @importer.import!(@parsec, data, config_bases: %w[NOT-A-CODE])

    assert_empty star_system.facilities
  end

  test 'stale empty string bases from generator yields no facilities without error' do
    data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_minimal.json')))
    data['bases'] = ''
    star_system = @importer.import!(@parsec, data)

    assert_empty star_system.facilities
  end

  test 'reimport recreates facilities from config_bases after deleting existing ones' do
    data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_minimal.json')))
    star_system = @importer.import!(@parsec, data)
    StarSystemFacility.create!(star_system: star_system, facility: facilities(:one))

    reimport_data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_minimal.json')))
    @importer.reimport!(star_system, reimport_data, config_bases: [facilities(:two).code])

    assert_equal [facilities(:two).code], star_system.facilities.pluck(:code)
  end

  test 'reimport falls back to generator response bases when config_bases is nil' do
    data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_minimal.json')))
    star_system = @importer.import!(@parsec, data)

    reimport_data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_minimal.json')))
    reimport_data['bases'] = [facilities(:two).code]
    @importer.reimport!(star_system, reimport_data)

    assert_equal [facilities(:two).code], star_system.facilities.pluck(:code)
  end

  test 'main world trade codes from the generator become the star system trade codes' do
    data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_main_world_named.json')))
    data['primaryStar']['stellarObjects'][0]['moons'][0]['tradeCodes'] =
      [trade_codes(:tc2).code, trade_codes(:tc1).code]
    star_system = @importer.import!(@parsec, data)

    assert_equal %w[T1 T2], star_system.main_world.trade_codes.order(:code).pluck(:code)
    assert_equal %w[T1 T2], star_system.trade_codes.order(:code).pluck(:code)
    assert_equal 'T1 T2', star_system.trade_codes_string
  end

  test 'cities are created from majorCityPopulations but left unnamed without a known language' do
    data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_cities.json')))
    star_system = @importer.import!(@parsec, data)

    planet = TerrestrialPlanet.find_by(star_system_id: star_system.id, orbit_sequence: 'A I')
    assert_equal [500_000, 300_000, 100_000], planet.cities.order(population: :desc).pluck(:population)
    assert planet.cities.all? { |city| city.name.nil? }
  end

  test 'cities are named when the system language is known' do
    data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_cities.json')))
    star_system = @importer.import!(@parsec, data, campaign: campaigns(:one), system_language: 'aslan')

    planet = TerrestrialPlanet.find_by(star_system_id: star_system.id, orbit_sequence: 'A I')
    assert_equal 3, planet.cities.count
    assert planet.cities.all? { |city| city.name.present? }
  end

  test 'moons get their own cities from their own majorCityPopulations' do
    data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_cities.json')))
    star_system = @importer.import!(@parsec, data, campaign: campaigns(:one), system_language: 'aslan')

    moon = Moon.find_by(star_system_id: star_system.id, orbit_sequence: 'A I m1')
    assert_equal [40_000, 10_000], moon.cities.order(population: :desc).pluck(:population)
    assert moon.cities.all? { |city| city.name.present? }
  end

  test 'reimport wipes and recreates cities without duplication' do
    data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_cities.json')))
    star_system = @importer.import!(@parsec, data)

    reimport_data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_cities.json')))
    @importer.reimport!(star_system, reimport_data)

    planet = TerrestrialPlanet.find_by(star_system_id: star_system.id, orbit_sequence: 'A I')
    moon = Moon.find_by(star_system_id: star_system.id, orbit_sequence: 'A I m1')
    assert_equal 3, planet.cities.count
    assert_equal 2, moon.cities.count
    assert_equal 5, City.where(stellar_object_id: [planet.id, moon.id]).count
  end

  def import_with_tidal_locks(planet_lock:, moon_lock:)
    data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_cities.json')))
    planet_data = data.dig('primaryStar', 'stellarObjects').find { |so| so['orbitSequence'] == 'A I' }
    planet_data['tidalLock'] = planet_lock
    planet_data['moons'].first['tidalLock'] = moon_lock
    star_system = @importer.import!(@parsec, data)

    [TerrestrialPlanet.find_by(star_system_id: star_system.id, orbit_sequence: 'A I'),
     Moon.find_by(star_system_id: star_system.id, orbit_sequence: 'A I m1')]
  end

  test 'every generator tidal effect records the body responsible as the target' do
    %w[1:1 3:2 prograde retrograde day-stretch].each do |value|
      planet, moon = import_with_tidal_locks(planet_lock: value, moon_lock: value)

      assert_equal planet.orbiting_id, planet.tidal_lock_target_id, value
      assert_equal planet.id, moon.tidal_lock_target_id, value
      assert_equal value, planet.tidal_lock, value
    end
  end

  test 'star system takes the main world name when the generator gave no system name' do
    data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_main_world_named.json')))
    star_system = @importer.import!(@parsec, data)

    assert_equal 'Zrenh', star_system.main_world.name
    assert_equal 'Zrenh', star_system.name
  end

  test 'reimport gives the star system the main world name when the generator gave no system name' do
    data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_main_world_named.json')))
    star_system = @importer.import!(@parsec, data)

    reimport_data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_main_world_named.json')))
    star_system = @importer.reimport!(star_system, reimport_data)

    assert_equal 'Zrenh', star_system.main_world.name
    assert_equal 'Zrenh', star_system.name
  end

  test 'planetoids are linked to their belt via planetoid_belt_id' do
    data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_planetoid.json')))
    star_system = @importer.import!(@parsec, data)

    belt = PlanetoidBelt.find_by(star_system_id: star_system.id)
    assert belt.present?, 'Expected a PlanetoidBelt to be imported'

    planetoids = Planetoid.where(star_system_id: star_system.id)
    assert_equal 2, planetoids.count

    planetoids.each do |planetoid|
      assert_equal belt.id, planetoid.planetoid_belt_id,
        "Expected planetoid #{planetoid.orbit_sequence} to reference the belt"
    end
  end

  test 'planetoids are linked to a belt given by its orbit sequence' do
    data = JSON.parse(File.read(Rails.root.join('test/fixtures/files/star_system_import_planetoid.json')))
    data['primaryStar']['stellarObjects'].each do |body|
      body['belt'] = body['belt']['orbitSequence'] if body['belt']
    end
    star_system = @importer.import!(@parsec, data)

    belt = PlanetoidBelt.find_by(star_system_id: star_system.id)
    assert_equal 2, belt.significant_bodies.count
  end
end
