# frozen_string_literal: true

# The rows of the Major Bodies table on the IISS Class IV Part P.B Survey form (form 0407K-IV PART P.B): a row for
# each planetoid recorded in a belt, as strings ready to print, nearest the star first.
#
# The table has room for only so many, so `largest` picks the planetoids to show when there are too many: the largest
# sizes first, and within a size the nearest the star. They are still listed in order of their distance.
class SurveyPlanetoidRows
  include SurveyFormatting

  Row = Struct.new(:object, :sah, :orbit, :au, :eccentricity, :period, :diameter, :density, :mass,
                   keyword_init: true)

  UNKNOWN = '?'
  # Between a period and its unit: a thin space, narrower than a word space.
  UNIT_SPACE = "\u2009"
  PERIOD_PLACES = 1
  # Planetoids are small: this many decimal places keep a mass in Earths from rounding away.
  MASS_PLACES = 6

  def initialize(belt)
    @belt = belt
  end

  # The planetoids in the belt, in order of their distance from the star.
  def planetoids
    @planetoids ||= by_distance(@belt.significant_bodies.to_a)
  end

  def rows
    @rows ||= planetoids.map { |planetoid| row(planetoid) }
  end

  # The rows for the `limit` largest planetoids (the nearest the star, of a size that is only partly taken), in order of
  # their distance from the star.
  def largest(limit)
    chosen = planetoids.sort_by.with_index do |planetoid, index|
      [-StellarObject::SIZE_CODES.index(planetoid.size_code).to_i, index]
    end.first(limit)
    by_distance(chosen).map { |planetoid| row(planetoid) }
  end

  # How many planetoids there are of each size, largest size first.
  def size_counts
    planetoids.group_by(&:size_code).sort_by { |size, _| -StellarObject::SIZE_CODES.index(size).to_i }
              .to_h { |size, group| [size, group.size] }
  end

  private

  def by_distance(planetoids)
    planetoids.sort_by { |planetoid| [planetoid.au.to_f, planetoid.orbit.to_f, planetoid.id] }
  end

  def row(planetoid)
    Row.new(object: planetoid.orbit_sequence.to_s, sah: sah(planetoid), orbit: decimal(planetoid.orbit),
            au: decimal(planetoid.au, 3), eccentricity: decimal(planetoid.eccentricity),
            period: spaced_period(planetoid.period), diameter: whole(planetoid.diameter),
            density: decimal(planetoid.density), mass: decimal(planetoid.mass, MASS_PLACES))
  end

  # In days under a year and years beyond, to one decimal, with a thin space before the unit, as in 1.0 y.
  def spaced_period(days)
    return BLANK if days.nil?
    return "#{decimal(days, PERIOD_PLACES)}#{UNIT_SPACE}d" if days < DAYS_PER_YEAR

    years = days / DAYS_PER_YEAR
    "#{years >= WHOLE_YEARS_FROM ? whole(years) : decimal(years, PERIOD_PLACES)}#{UNIT_SPACE}y"
  end

  def sah(planetoid)
    return planetoid.uwp if planetoid.uwp.present?

    [planetoid.size_code.presence || UNKNOWN, hex(planetoid.atmosphere_code), hex(planetoid.hydrographics_code)].join
  end

  def hex(code) = code.nil? ? UNKNOWN : HexDigit.hex_digit(code)
end
