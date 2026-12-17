# frozen_string_literal: true

# The solar day: how long the star takes to return to the same place in the sky. It differs from
# the rotation (the sidereal day) because the body moves along its orbit while it turns. The
# generator supplies it as solarDay; bodies generated before it did are calculated here from the
# rotation and the year, using the same rules, so worlds don't need regenerating to show it.
module HasSolarDay
  extend ActiveSupport::Concern

  HOURS_PER_DAY = 24
  # Below this a solar day reads better in hours than in days.
  HOURS_DISPLAY_LIMIT = 48

  # Whether the body spins the same way as the orbit that carries it around the star.
  SPIN_WITH_ORBIT = 1
  SPIN_AGAINST_ORBIT = -1

  # An axial tilt beyond 90° turns the body upside down relative to its orbit, so it spins backwards.
  RETROGRADE_AXIAL_TILT = 90
  RETROGRADE_TIDAL_DRAG = 'retrograde'

  def effective_solar_day
    stored = data&.dig('solar_day')
    return stored.to_f if stored.present?
    return if permanent_day?

    calculated_solar_day
  end

  # Locked 1:1 to its star: one face is always lit, so the star never moves in the sky.
  def permanent_day?
    synchronous_tidal_lock? && tidal_lock_target.is_a?(Star)
  end

  def solar_day_description
    return 'Permanent day (1:1 lock)' if permanent_day? && data&.dig('solar_day').blank?

    hours = effective_solar_day
    return if hours.nil?
    return "#{format('%.2f', hours)} hours" if hours < HOURS_DISPLAY_LIMIT

    "#{format('%.2f', hours / HOURS_PER_DAY)} days"
  end

  private

  # 1/solar = 1/rotation - 1/year for a body spinning with its orbit; + 1/year against it.
  def calculated_solar_day
    sidereal = rotation.to_f
    year = solar_year_hours
    return unless sidereal.positive? && year&.positive?

    rate = (1.0 / sidereal) - (spin_direction / year)
    return if rate.abs < Float::EPSILON

    (1.0 / rate).abs
  end

  # How long the star takes to circle the sky with no rotation at all: the body's own year, or for
  # a moon its planet's year, since the moon is carried around the star with its planet.
  def solar_year_hours
    parent = orbiting
    return if parent.nil?

    year_body = parent.is_a?(Star) ? self : parent
    return unless year_body.respond_to?(:period) && !year_body.is_a?(Star)

    year_body.period.to_f * HOURS_PER_DAY
  end

  def spin_direction
    against = tidal_lock == RETROGRADE_TIDAL_DRAG || axial_tilt.to_f > RETROGRADE_AXIAL_TILT
    # A moon's spin is measured against its orbit around the planet; a retrograde moon orbit runs
    # against the planet's orbit around the star, so it reverses the moon's sense relative to the star.
    against = !against if orbits_planet? && retrograde
    against ? SPIN_AGAINST_ORBIT : SPIN_WITH_ORBIT
  end

  def orbits_planet?
    orbiting.present? && !orbiting.is_a?(Star)
  end
end
