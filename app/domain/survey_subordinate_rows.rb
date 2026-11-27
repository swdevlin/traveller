# frozen_string_literal: true

# The rows of the Subordinates table on the IISS Class IV Part P Survey form (form 0407F-IV PART P): a row for each
# moon of a world, nearest first, as strings ready to print.
#
# The table has room for only so many, so `largest` picks the moons to show when there are too many: the largest sizes
# first, and within a size the nearest the world. They are still listed in order of their distance.
#
# A moon's orbit is stored in planetary diameters; the kilometres are worked out from the world's diameter, and the
# angular size it has in the world's sky from both. Orbital periods are in hours, days or years, each with its unit.
class SurveySubordinateRows
  include SurveyFormatting

  Row = Struct.new(:object, :sah, :orbit_pd, :orbit_km, :eccentricity, :diameter, :density, :mass, :period, :size,
                   keyword_init: true)

  UNKNOWN = '?'
  HOURS_PER_DAY = 24

  def initialize(world)
    @world = world
  end

  # The world's moons, nearest first.
  def moons
    @moons ||= @world.moons.order(:orbit, :id).to_a
  end

  def rows
    @rows ||= moons.map { |moon| row(moon) }
  end

  # How many moons there are of each size, largest size first.
  def size_counts
    moons.group_by(&:size_code).sort_by { |size, _| -StellarObject::SIZE_CODES.index(size).to_i }
         .to_h { |size, group| [size, group.size] }
  end

  # The rows for the `limit` largest moons, in order of their distance from the world.
  def largest(limit)
    chosen = moons.sort_by.with_index { |moon, index| [-StellarObject::SIZE_CODES.index(moon.size_code).to_i, index] }
                  .first(limit)
    moons.select { |moon| chosen.include?(moon) }.map { |moon| row(moon) }
  end

  private

  def row(moon)
    distance = distance_km(moon)
    Row.new(object: moon.orbit_sequence.to_s, sah: sah(moon), orbit_pd: decimal(moon.orbit, 1),
            orbit_km: distance ? number_with_delimiter(distance.round) : BLANK,
            eccentricity: decimal(moon.eccentricity), diameter: whole(moon.diameter),
            density: decimal(moon.density), mass: decimal(moon.mass, MASS_PRECISION),
            period: moon_period(moon.period), size: angular_size(moon, distance))
  end

  # In hours under a day, days under a year, and years beyond, to one decimal.
  def moon_period(days)
    return BLANK if days.nil?
    return "#{decimal(days * HOURS_PER_DAY, 1)} h" if days < 1
    return "#{decimal(days, 1)} d" if days < DAYS_PER_YEAR

    "#{decimal(days / DAYS_PER_YEAR, 1)} y"
  end

  def distance_km(moon)
    moon.orbit && @world.diameter ? moon.orbit * @world.diameter : nil
  end

  # The degrees of sky the moon covers, seen from the world's surface.
  def angular_size(moon, distance)
    return BLANK unless distance&.positive? && moon.diameter

    decimal(Math.atan(moon.diameter / (2 * distance)) * 2 * 180 / Math::PI)
  end

  def sah(moon)
    return moon.uwp if moon.uwp.present?

    [moon.size_code.presence || UNKNOWN, hex(moon.atmosphere_code), hex(moon.hydrographics_code)].join
  end

  def hex(code) = code.nil? ? UNKNOWN : HexDigit.hex_digit(code)
end
