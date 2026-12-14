# frozen_string_literal: true

require 'test_helper'

class GeneratorMappingsTest < ActiveSupport::TestCase
  test 'assign_data_from_generator keeps the orbit sequence when the payload has none' do
    planet = TerrestrialPlanet.new(orbit_sequence: 'A II')

    planet.assign_data_from_generator({ 'orbit' => 2.0, 'au' => 1.0 })

    assert_equal 'A II', planet.orbit_sequence
  end

  test 'assign_data_from_generator takes the orbit sequence from the payload when present' do
    planet = TerrestrialPlanet.new(orbit_sequence: 'A II')

    planet.assign_data_from_generator({ 'orbit' => 2.0, 'au' => 1.0, 'orbitSequence' => 'A III' })

    assert_equal 'A III', planet.orbit_sequence
  end

  test 'tech level capabilities below zero from the generator are clamped to zero' do
    tl = GeneratorMappings.build_tech_level_from_generator(
      { 'code' => 3, 'spaceTransport' => -1, 'airTransport' => 2, 'energy' => nil }
    )

    assert_equal 0, tl['space']
    assert_equal 2, tl['air']
    assert_equal 3, tl['energy']
  end

  test 'generator hydrographics are stored in the generator layout' do
    planet = TerrestrialPlanet.new
    block = { 'code' => 7, 'percentage' => 73, 'geography' => 'ocean', 'liquid' => 'Water', 'previousLiquid' => nil,
              'distribution' => { 'roll' => 6, 'description' => 'Slightly Skewed',
                                  'effect' => 'Roughly 60-70% of surface coverage is in major bodies' } }

    planet.assign_data_from_generator({ 'orbit' => 2.0, 'au' => 1.0, 'hydrographics' => block })

    assert_equal block, planet.data['hydrographics']
    assert_equal 6, planet.hydrographics_distribution
  end

  test 'generator hydrographics on a dry world store no distribution' do
    planet = TerrestrialPlanet.new
    block = { 'code' => 0, 'percentage' => 0, 'distribution' => nil, 'geography' => nil,
              'liquid' => 'Water', 'previousLiquid' => nil }

    planet.assign_data_from_generator({ 'orbit' => 2.0, 'au' => 1.0, 'hydrographics' => block })

    assert_equal block, planet.data['hydrographics']
    assert_nil planet.hydrographics_distribution
  end
end
