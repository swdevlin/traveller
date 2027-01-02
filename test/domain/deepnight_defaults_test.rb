require 'test_helper'

class DeepnightDefaultsTest < ActiveSupport::TestCase
  test 'every bundled subsector gives a valid build' do
    invalid = DeepnightDefaults.sectors.flat_map do |data|
      sector = Sector.new(name: data['name'], x: data['X'], y: data['Y'])
      data['subsectors'].filter_map do |entry|
        row, column = (entry['index'].ord - 'A'.ord).divmod(4)
        subsector = Subsector.new(sector: sector, x: column + 1, y: row + 1)
        subsector.apply_deepnight_defaults!(data)
        errors = BuildConfigSchema.call(YAML.safe_load(subsector.build)).errors.to_h
        "#{data['name']} #{entry['index']}: #{errors}" if errors.any?
      rescue StandardError => e
        "#{data['name']} #{entry['index']}: #{e.class} #{e.message}"
      end
    end

    assert_empty invalid
  end

  # Each stop on the route in The Crossing, with its sector hex and the book's distance in parsecs from the stop before.
  # DSR-17 is the unnamed comet found after DSR-16 proves to have no ice.
  CROSSING_SECTOR_OFFSETS = {
    'Crossing Spinward' => [-32, 0], 'Crossing' => [0, 0], 'Brittia' => [0, 40], 'Best Prospect' => [0, -40]
  }.freeze
  CROSSING_CLEARANCE = 4
  LANDFALL = 'FSR-1'
  LANDFALL_CLEARANCE = 2
  LANDFALL_TO_NEXT_SYSTEM = 3
  CROSSING_ROUTE = [
    ['DSR-1', 'Crossing Spinward', '3102', nil], ['DSR-2', 'Crossing', '0105', 4], ['DSS-1', 'Crossing', '0205', 1],
    ['DSR-3', 'Crossing', '0308', 3], ['DSS-2', 'Crossing', '0710', 4], ['DSR-4', 'Crossing', '1008', 3],
    ['DSS-3', 'Crossing', '1210', 3], ['DSS-4', 'Crossing', '1610', 4], ['DSR-5', 'Crossing', '1813', 4],
    ['DSR-6', 'Crossing', '1816', 3], ['DSA-1', 'Crossing', '1918', 2], ['DSR-7', 'Crossing', '1922', 4],
    ['DSR-8', 'Crossing', '2022', 1], ['DSA-2', 'Crossing', '2124', 2], ['DSS-5', 'Crossing', '2127', 3],
    ['DSR-9', 'Crossing', '1928', 2], ['DSR-10', 'Crossing', '1830', 3], ['DSR-11', 'Crossing', '2132', 3],
    ['DSR-12', 'Crossing', '1935', 4], ['DSS-6', 'Crossing', '1938', 3], ['DSA-3', 'Crossing', '1839', 2],
    ['DSR-13', 'Brittia', '1501', 3], ['DSR-14', 'Brittia', '1402', 2], ['DSR-15', 'Brittia', '1405', 3],
    ['DSS-7', 'Brittia', '1307', 2], ['DSR-16', 'Brittia', '1309', 2], ['DSR-17', 'Brittia', '1410', 2],
    ['FSR-1', 'Brittia', '1712', 3]
  ].freeze

  test 'the Crossing route is laid out as in the book' do
    expected = CROSSING_ROUTE.to_h { |name, sector, hex, _| [name, [sector, hex]] }

    assert_equal expected, crossing_stops('required').merge(crossing_stops('rogues')).except(nil)
    CROSSING_ROUTE.each_cons(2) do |from, to|
      assert_equal to.last, parsecs_between(from[1, 2], to[1, 2]), "#{from.first} to #{to.first}"
    end
  end

  # Last Prospect is left out: its systems there are mapped, and the first jump of the crossing starts from them.
  test 'no other star system can be generated near the Crossing route' do
    stars = crossing_hexes('required').map(&:last)
    nearby = CROSSING_SECTOR_OFFSETS.keys.product((1..32).to_a, (1..40).to_a).filter_map do |sector, column, row|
      place = [sector, format('%02d%02d', column, row)]
      place if CROSSING_ROUTE.any? do |name, *stop, _|
        parsecs_between(stop, place) <= (name == LANDFALL ? LANDFALL_CLEARANCE : CROSSING_CLEARANCE)
      end
    end

    assert_equal (nearby - stars).sort, crossing_hexes('exclude').map(&:last).sort
    assert_empty crossing_hexes('systems')
  end

  test 'the journey can continue from landfall, and only from there' do
    _, next_system = crossing_hexes('required').find { |name, _| name.nil? }
    distances = CROSSING_ROUTE.to_h { |name, *stop, _| [name, parsecs_between(stop, next_system)] }

    assert_equal LANDFALL_TO_NEXT_SYSTEM, distances.delete(LANDFALL)
    assert_operator distances.values.min, :>, CROSSING_CLEARANCE
  end

  private

  def crossing_stops(key) = crossing_hexes(key).to_h

  def crossing_hexes(key)
    DeepnightDefaults.sectors.select { |data| CROSSING_SECTOR_OFFSETS.key?(data['name']) }.flat_map do |data|
      data['subsectors'].flat_map do |entry|
        row, column = (entry['index'].ord - 'A'.ord).divmod(4)
        Array(entry[key]).map do |stop|
          [stop['name'], [data['name'], format('%02d%02d', (column * 8) + stop['x'], (row * 10) + stop['y'])]]
        end
      end
    end
  end

  def parsecs_between(from, to)
    (x1, z1), (x2, z2) = [from, to].map do |sector, hex|
      column, row = hex.scan(/../).map(&:to_i).zip(CROSSING_SECTOR_OFFSETS.fetch(sector)).map(&:sum)
      [column, row - ((column + (column % 2)) / 2)]
    end
    [(x1 - x2).abs, (z1 - z2).abs, (x1 - x2 + z1 - z2).abs].max
  end
end
