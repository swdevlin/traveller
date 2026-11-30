require 'test_helper'

class MoonPositionBackfillTest < ActiveSupport::TestCase
  setup do
    @planet = stellar_objects(:moons_test_gas_giant)
    @planet.update_columns(orbit_x: 150_000_000.0, orbit_y: 20_000_000.0)
    @moon = stellar_objects(:moons_test_significant_moon)
    @moon.update_columns(orbit_x: 0.0, orbit_y: 0.0, orbit: 20, eccentricity: 0.1)
  end

  test 'a dry run counts the moons but changes nothing' do
    backfill = MoonPositionBackfill.new.call

    assert_operator backfill.placed, :>=, 1
    assert_equal [0.0, 0.0], @moon.reload.then { |m| [m.orbit_x, m.orbit_y] }
  end

  test 'applying places the moon around its planet and keeps its periapsis' do
    MoonPositionBackfill.new.call(apply: true)
    @moon.reload

    assert_not_nil @moon.longitude_of_periapsis
    distance = @moon.orbit_distance_from_parent_km
    semi_major = 20 * @planet.diameter.to_f
    assert_operator distance, :>=, semi_major * 0.9 - 1
    assert_operator distance, :<=, semi_major * 1.1 + 1
  end

  test 'applying touches the planet so its cached moon map expires' do
    @planet.update_columns(updated_at: 1.day.ago)

    assert_changes -> { @planet.reload.cache_key_with_version } do
      MoonPositionBackfill.new.call(apply: true)
    end
  end

  test 'a dry run does not touch the planet' do
    @planet.update_columns(updated_at: 1.day.ago)

    assert_no_changes -> { @planet.reload.cache_key_with_version } do
      MoonPositionBackfill.new.call
    end
  end

  test 'a moon whose planet has no position is skipped' do
    @planet.update_columns(orbit_x: 0.0, orbit_y: 0.0)
    backfill = MoonPositionBackfill.new.call(apply: true)

    assert_equal 0, backfill.placed
    assert_operator backfill.skipped[:planet_unpositioned], :>=, 1
    assert_equal [0.0, 0.0], @moon.reload.then { |m| [m.orbit_x, m.orbit_y] }
  end

  test 'positioned moons are left alone' do
    @moon.update_columns(orbit_x: 150_500_000.0, orbit_y: 20_000_000.0)
    MoonPositionBackfill.new.call(apply: true)

    assert_equal 150_500_000.0, @moon.reload.orbit_x
  end
end
