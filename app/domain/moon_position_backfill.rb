# frozen_string_literal: true

# Places moons that have no stored position (`orbit_x`/`orbit_y` of nil or exactly 0, which the generator leaves for
# moons), on a random point of their own orbit around their planet, as when a moon is added in the UI.
# Moons already positioned are left alone, as are those whose planet has no position or diameter to place them by.
#
# Works against the current tenant. Makes no changes unless called with `apply: true`.
class MoonPositionBackfill
  BATCH_SIZE = 1000

  attr_reader :placed, :skipped

  def initialize(random: Random.new)
    @random = random
    @placed = 0
    @skipped = Hash.new(0)
  end

  def call(apply: false)
    unpositioned.includes(:orbiting).find_in_batches(batch_size: BATCH_SIZE) do |batch|
      StellarObject.transaction do
        placed = batch.select { |moon| place(moon, apply) }
        touch_planets(placed) if apply
      end
    end
    self
  end

  private

  def unpositioned
    Moon.where('COALESCE(orbit_x, 0) = 0 AND COALESCE(orbit_y, 0) = 0')
  end

  def place(moon, apply)
    planet = moon.orbiting
    return skip(:no_planet) unless planet
    return skip(:planet_unpositioned) if planet.orbit_x.to_f.zero? && planet.orbit_y.to_f.zero?

    position = OrbitPositionCalculator.for_moon(moon: moon, planet: planet, random: @random)
    return skip(:no_orbit_or_planet_diameter) unless position

    @placed += 1
    return true unless apply

    moon.assign_orbit_position(position)
    moon.update_columns(orbit_x: moon.orbit_x, orbit_y: moon.orbit_y, data: moon.data)
    true
  end

  # update_columns skips the touch on the orbiting association, so bump the planets by hand to expire their
  # cached moon maps.
  def touch_planets(moons)
    planet_ids = moons.map(&:orbiting_id).uniq
    StellarObject.where(id: planet_ids).touch_all if planet_ids.any?
  end

  def skip(reason)
    @skipped[reason] += 1
    false
  end
end
