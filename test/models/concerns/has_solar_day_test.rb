# frozen_string_literal: true

require 'test_helper'

# Reference cases are shared with the generator's solarDay spec, so the two calculations agree.
class HasSolarDayTest < ActiveSupport::TestCase
  HOURS_PER_DAY = 24

  def setup
    @star = stellar_objects(:primary_for_hierarchy)
  end

  def planet(period_days:, rotation:, axial_tilt: 0.0, tidal_lock: nil, locked_to: nil, solar_day: nil)
    data = { 'period' => period_days, 'rotation' => rotation, 'axial_tilt' => axial_tilt,
             'tidal_lock' => tidal_lock, 'solar_day' => solar_day }.compact
    TerrestrialPlanet.new(orbiting: @star, data: data, tidal_lock_target: locked_to)
  end

  test 'Earth: a day of 23.93 hours against the stars is 24 hours sunrise to sunrise' do
    earth = planet(period_days: 365.256, rotation: 23.9345, axial_tilt: 23.4)

    assert_in_delta 24.0, earth.effective_solar_day, 0.01
    assert_equal '24.00 hours', earth.solar_day_description
  end

  test 'Venus: an axial tilt beyond 90 degrees spins against the orbit' do
    venus = planet(period_days: 224.7, rotation: 5832.5, axial_tilt: 177.4)

    assert_in_delta 2802, venus.effective_solar_day, 1
  end

  test 'retrograde tidal drag spins against the orbit' do
    world = planet(period_days: 224.7, rotation: 5832.5, tidal_lock: 'retrograde', locked_to: @star)

    assert_in_delta 2802, world.effective_solar_day, 1
  end

  test 'a 3:2 resonance has a solar day of exactly two years' do
    year = 51.66283472618012 * HOURS_PER_DAY
    world = planet(period_days: 51.66283472618012, rotation: year * 2 / 3, tidal_lock: '3:2', locked_to: @star)

    assert_in_delta year * 2, world.effective_solar_day, 0.01
    assert_equal "#{format('%.2f', year * 2 / HOURS_PER_DAY)} days", world.solar_day_description
  end

  test 'a 1:1 lock to the star is permanent day' do
    world = planet(period_days: 77.5, rotation: 77.5 * HOURS_PER_DAY, tidal_lock: '1:1', locked_to: @star)

    assert world.permanent_day?
    assert_nil world.effective_solar_day
    assert_equal 'Permanent day (1:1 lock)', world.solar_day_description
  end

  test 'a target chosen by hand on the star reads as permanent day' do
    world = planet(period_days: 77.5, rotation: 30.0, locked_to: @star)

    assert world.permanent_day?
    assert_nil world.effective_solar_day
  end

  test 'a moon locked 1:1 to its planet has a solar day of one synodic month' do
    earth = planet(period_days: 365.256, rotation: 23.9345)
    moon = Moon.new(orbiting: earth, tidal_lock_target: earth,
                    data: { 'period' => 27.3217, 'rotation' => 27.3217 * HOURS_PER_DAY, 'axial_tilt' => 6.7, 'tidal_lock' => '1:1' })

    assert_not moon.permanent_day?
    assert_in_delta 29.53, moon.effective_solar_day / HOURS_PER_DAY, 0.01
  end

  test 'a retrograde moon orbit reverses the moon spin relative to the star' do
    earth = planet(period_days: 365.256, rotation: 23.9345)
    moon = Moon.new(orbiting: earth, tidal_lock_target: earth,
                    data: { 'period' => 27.3217, 'rotation' => 27.3217 * HOURS_PER_DAY, 'axial_tilt' => 0.0,
                            'tidal_lock' => '1:1', 'retrograde' => true })

    # 1/S = 1/sidereal month + 1/year
    expected = 1.0 / ((1.0 / (27.3217 * HOURS_PER_DAY)) + (1.0 / (365.256 * HOURS_PER_DAY)))
    assert_in_delta expected, moon.effective_solar_day, 0.01
  end

  test 'a solar day from the generator wins over the calculation and over permanent day' do
    world = planet(period_days: 77.5, rotation: 77.5 * HOURS_PER_DAY, tidal_lock: '1:1', locked_to: @star, solar_day: 1234.5)

    assert_equal 1234.5, world.effective_solar_day
    assert_equal '51.44 days', world.solar_day_description
  end

  test 'a rogue body, or one with no rotation, has no solar day' do
    rogue = TerrestrialPlanet.new(data: { 'period' => 100.0, 'rotation' => 20.0 })
    still = planet(period_days: 100.0, rotation: nil)

    assert_nil rogue.effective_solar_day
    assert_nil rogue.solar_day_description
    assert_nil still.effective_solar_day
  end

  test 'gas giants calculate a solar day too' do
    giant = GasGiant.new(orbiting: @star, data: { 'period' => 4332.6, 'rotation' => 9.925, 'axial_tilt' => 3.1 })

    assert_in_delta 9.926, giant.effective_solar_day, 0.001
  end
end
