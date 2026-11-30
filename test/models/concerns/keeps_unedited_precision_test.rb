require 'test_helper'

class KeepsUneditedPrecisionTest < ActiveSupport::TestCase
  def planet
    @planet ||= TerrestrialPlanet.new(orbit: 1.2960234, eccentricity: 0.0039312, inclination: 40.0)
                                 .tap(&:clear_changes_information)
  end

  test 'an orbit submitted as the form showed it keeps its full precision and is not a change' do
    planet.orbit = '1.29602'

    assert_in_delta 1.2960234, planet.orbit, 1e-9
    assert_not planet.orbit_changed?
  end

  test 'an edited orbit is taken' do
    planet.orbit = '1.3'

    assert_in_delta 1.3, planet.orbit, 1e-9
    assert planet.orbit_changed?
  end

  test 'eccentricity and inclination submitted as shown are not changes' do
    planet.eccentricity = '0.00393'
    planet.inclination = '40'

    assert_in_delta 0.0039312, planet.eccentricity, 1e-12
    assert_not planet.eccentricity_changed?
    assert_not planet.inclination_changed?
  end

  test 'a value too small to show at the precision is kept when submitted as shown' do
    planet.eccentricity = 0.0000012
    planet.clear_changes_information
    planet.eccentricity = '0.000001'

    assert_in_delta 0.0000012, planet.eccentricity, 1e-12
    assert_not planet.eccentricity_changed?
  end

  test 'a value set in code is always taken' do
    planet.orbit = 1.29602

    assert_in_delta 1.29602, planet.orbit, 1e-9
    assert planet.orbit_changed?
  end
end
