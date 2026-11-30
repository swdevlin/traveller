# frozen_string_literal: true

# The rows of the Objects table on the IISS Class II/III Survey form (form 0421D-II.III), as strings ready to print.
#
# Every planet, planetoid belt and gas giant orbiting a star has a row, nearest the primary first, grouped by what it
# circles (Aab, AB, B, Cab). A moon that is populated, or is the system's main world, is a candidate for being a world
# in its own right, so it has a row of its own after the planets; the rest of a planet's moons are listed in its Notes.
#
# SAH/UWP is the whole UWP of a world that has one, else its size, atmosphere and hydrographics (`?` where not yet
# known), `G` and the size class and diameter in Earth diameters for a gas giant, and 000 for a belt. Notes holds a gas
# giant's mass in Earths (⊕), HZ for a world in the habitable zone, Rnn for rings, then a code for each moon: its
# size, or its SAH for one with a row of its own (marked * for the main world). With `spelled_out`, a gas giant's
# SAH/UWP is its size in words (Large gas giant), for a table with room for it, and a belt's is its UWP if it has one.
class SurveyObjectRows
  include SurveyFormatting

  Row = Struct.new(:primary, :object, :orbit, :au, :eccentricity, :period, :sah, :sub, :notes, keyword_init: true)

  UNKNOWN = '?'
  NOT_APPLICABLE = 'n/a'
  # A world is in the habitable zone when its orbit is within this many Orbit#s of the HZCO.
  HABITABLE_ZONE_WIDTH = 1.0
  EARTH_DIAMETER_KM = 12_742.0
  MAIN_WORLD_MARK = '*'
  BELT_SAH = '000'
  GAS_GIANT_SPELLED_OUT = 'gas giant'

  # With `whole_days`, a period that is in days is given to the nearest day.
  def initialize(star_system, whole_days: false, spelled_out: false)
    @system = star_system
    @whole_days = whole_days
    @spelled_out = spelled_out
    @main_world_id = star_system.main_world_id
  end

  def rows
    @rows ||= planets.map { |planet| planet_row(planet) } + listed_moons.map { |moon| moon_row(moon) }
  end

  # The rows for the planets, belts and gas giants that orbit the given star, nearest first.
  def rows_orbiting(star)
    bodies_orbiting(star).map { |planet| planet_row(planet) }
  end

  # The planets, belts and gas giants that orbit the given star, nearest first.
  def bodies_orbiting(star)
    planets.select { |planet| planet.orbiting_id == star.id }.sort_by { |planet| planet.orbit.to_f }
  end

  private

  def planets
    @planets ||= @system.stellar_objects.where(type: StellarObject::WORLD_COUNT_TYPES).where.not(orbit_sequence: nil)
                        .to_a.sort_by { |planet| [group_key(planet), planet.orbit.to_f] }
  end

  # Planets are grouped by the stars they circle, the nearest in first: Aab, AB, B, Cab.
  def group_key(planet)
    letters = primary_of(planet).delete('^A-Z')
    [letters[-1].to_s, -letters.length]
  end

  def primary_of(planet) = planet.orbit_sequence.split.first.to_s

  def moons_by_planet
    @moons_by_planet ||= Moon.where(orbiting_id: planets.map(&:id)).order(:orbit, :id).group_by(&:orbiting_id)
  end

  def ring_counts
    @ring_counts ||= Ring.where(orbiting_id: planets.map(&:id)).group(:orbiting_id).count
  end

  def listed_moons
    planets.flat_map { |planet| moons_by_planet.fetch(planet.id, []).select { |moon| listed?(moon) } }
  end

  def listed?(moon) = moon.id == @main_world_id || moon.population_code.to_i.positive?

  def planet_row(planet)
    moons = moons_by_planet.fetch(planet.id, [])
    belt = planet.is_a?(PlanetoidBelt)
    Row.new(primary: primary_of(planet), object: planet.orbit_sequence, orbit: decimal(planet.orbit),
            au: decimal(planet.au, 3), eccentricity: belt ? NOT_APPLICABLE : decimal(planet.eccentricity),
            period: period(planet.period, whole_days: @whole_days), sah: sah(planet), sub: belt ? UNKNOWN : moons.size.to_s,
            notes: planet_notes(planet, moons).join(', '))
  end

  def moon_row(moon)
    Row.new(primary: moon.orbiting.orbit_sequence, object: moon_name(moon), orbit: BLANK, au: BLANK,
            eccentricity: BLANK, period: BLANK, sah: sah(moon), sub: BLANK, notes: '')
  end

  # "A IV.1" => "A IV a"
  def moon_name(moon)
    planet, index = moon.orbit_sequence.to_s.split('.')
    return moon.orbit_sequence.to_s if index.nil?

    "#{planet} #{('a'.ord + index.to_i - 1).chr}"
  end

  def planet_notes(planet, moons)
    notes = []
    notes << "#{decimal(planet.mass, 0)}⊕" if planet.is_a?(GasGiant) && planet.mass
    notes << 'HZ' if habitable_zone?(planet)
    notes << format('R%02d', ring_counts[planet.id]) if ring_counts[planet.id]
    notes + moons.map { |moon| moon_note(moon) }
  end

  def moon_note(moon)
    return moon.size_code.to_s unless listed?(moon)

    "#{sah(moon)}#{MAIN_WORLD_MARK if moon.id == @main_world_id}"
  end

  def habitable_zone?(planet)
    return false if planet.is_a?(GasGiant) || planet.effective_hzco_deviation.nil?

    planet.effective_hzco_deviation.abs <= HABITABLE_ZONE_WIDTH
  end

  def sah(body)
    return (@spelled_out && body.uwp.presence) || BELT_SAH if body.is_a?(PlanetoidBelt)
    return spelled_out_gas_giant(body) if body.is_a?(GasGiant) && @spelled_out
    return gas_giant_sah(body) if body.is_a?(GasGiant)
    return body.uwp if body.uwp.present?

    [body.size_code.presence || UNKNOWN, hex(body.atmosphere_code), hex(body.hydrographics_code)].join
  end

  def gas_giant_sah(giant)
    diameter = giant.diameter ? hex((giant.diameter / EARTH_DIAMETER_KM).round) : UNKNOWN
    "G#{giant.code.to_s[1] || UNKNOWN}#{diameter}"
  end

  # "Large gas giant", or just "Gas giant" if its size is not known.
  def spelled_out_gas_giant(giant)
    [GasGiant::SIZES[giant.code], GAS_GIANT_SPELLED_OUT].compact.join(' ').upcase_first
  end

  def hex(code) = code.nil? ? UNKNOWN : HexDigit.hex_digit(code)
end
