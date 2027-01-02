require 'test_helper'

class SectorSystemsExporterTest < ActiveSupport::TestCase
  setup do
    @sector = Sector.create!(name: 'Export Sector', x: 9060, y: 9060, skip_subsector_creation: true)
    @empty_system = build_system('0203')
    @system = build_system('0102', name: 'Regina')
    @system.update!(main_world: build_world(@system), allegiance: allegiances(:one))
    @system.facilities = [facility('N'), facility('S')]
    @system.main_world.trade_codes = [trade_code('Ri'), trade_code('Ag')]
  end

  test 'exports the summary of each system' do
    assert_equal(
      {
        address: '0102',
        name: 'Regina',
        allegiance: '3eIm',
        uwp: 'A788899-C',
        significance: 4,
        wtn: 10.5,
        trade_codes: 'Ag Ri',
        bases: 'N S'
      },
      export[:systems].first
    )
  end

  test 'works out the significance and WTN of a world stored without them' do
    world = @system.main_world
    world.update!(data: world.data.except('economics'))
    system = export[:systems].first

    assert_equal 5, system[:significance]
    assert_equal 10, system[:wtn]
  end

  test 'a system without a main world has empty details' do
    system = export[:systems].last

    assert_equal '0203', system[:address]
    assert_nil system[:allegiance]
    assert_nil system[:uwp]
    assert_nil system[:significance]
    assert_nil system[:wtn]
    assert_equal '', system[:trade_codes]
    assert_equal '', system[:bases]
  end

  test 'lists only the systems of the sector, in hex order' do
    assert_equal({ name: 'Export Sector', x: 9060, y: 9060 }, export[:sector])
    assert_equal %w[0102 0203], export[:systems].pluck(:address)
  end

  test 'exports network links, including those that cross the sector border' do
    neighbour = Sector.create!(name: 'Neighbour', x: 9061, y: 9060, skip_subsector_creation: true)
    outside = build_system('0101', sector: neighbour)
    network = JumpRoute.create!(name: 'Express Boat', route_type: 'network')
    link(network, @system, @empty_system)
    link(network, @system, outside)
    link(JumpRoute.create!(name: 'Plotted', route_type: 'plotted'), @empty_system, outside)

    assert_equal({ 'Express Boat' => [['0102', 'Neighbour 0101'], %w[0203 0102]] }, export[:network_links])

    neighbour.discard!
    assert_equal({ 'Express Boat' => [%w[0203 0102]] }, export[:network_links])
  end

  private

  def link(route, from, to) = JumpRouteLink.create!(jump_route: route, from_star_system: from, to_star_system: to)

  def export = SectorSystemsExporter.new(@sector).call

  def build_system(hex, name: nil, sector: @sector)
    parsec = Parsec.new(sector: sector)
    parsec.hex_code = hex
    parsec.save!
    StarSystem.create!(parsec: parsec, name: name)
  end

  def build_world(system)
    star = Star.create!(name: 'Star', star_system: system, parsec: system.parsec, type: 'Star')
    planet = TerrestrialPlanet.new(name: 'Regina', orbiting: star, orbit: 1, size_code: '7')
    planet.starport_code = 'A'
    planet.atmosphere_code = 8
    planet.hydrographics_code = 8
    planet.population_code = 8
    planet.government_code = 9
    planet.law_level_code = 9
    planet.tech_level_code = 12
    planet.data = planet.data.merge('economics' => { 'importance' => 4, 'worldTradeNumber' => 10.5 })
    planet.save!
    planet
  end

  def facility(code) = Facility.find_or_create_by!(code: code) { |f| f.name = code }

  def trade_code(code)
    TradeCode.find_or_create_by!(code: code) { |tc| tc.definition = code }
  end
end
