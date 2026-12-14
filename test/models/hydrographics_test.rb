require 'test_helper'

class HydrographicsTest < ActiveSupport::TestCase
  include StellarObjectsHelper
  include ActionView::Helpers::NumberHelper

  def build_planet(hydrographics)
    star_system = StarSystem.create!(name: 'Hydro World', parsec: parsecs(:one))
    star = Star.create!(star_system: star_system, colour: 'Yellow', stellar_type: 'G', stellar_subtype: 2, luminosity: 'V')
    TerrestrialPlanet.create!(orbiting: star, orbit: 1.0, size_code: '5', atmosphere_code: 6, hydrographics: hydrographics)
  end

  test 'percentage round trips through the data hash' do
    planet = build_planet('code' => 7, 'liquid' => 'Water', 'percentage' => 71.4,
                          'distribution' => { 'roll' => 5, 'description' => 'Mixed', 'effect' => 'Some effect' })

    assert_in_delta 71.4, planet.reload.hydrographics_percentage
    assert_in_delta 71.4, planet.data.dig('hydrographics', 'percentage')
  end

  GENERATED = {
    'code' => 6, 'percentage' => 60,
    'distribution' => { 'roll' => 5, 'description' => 'Mixed',
                        'effect' => 'Mix of major and minor bodies: roughly 40-60% of body coverage is major' },
    'geography' => 'ocean', 'liquid' => 'Molten Sodium', 'previousLiquid' => 'Water'
  }.freeze

  test 'the generator layout round trips unchanged' do
    assert_equal GENERATED, Hydrographics.from_hash(GENERATED).to_h
  end

  test 'a row stored before the backfill reads its integer roll with the table text' do
    hydrographics = Hydrographics.from_hash('code' => 6, 'liquid' => 'Water', 'distribution' => 5)

    assert_equal({ 'roll' => 5, 'description' => 'Mixed',
                   'effect' => 'Mix of major and minor bodies: roughly 40-60% of body coverage is major' },
                 hydrographics.distribution)
    assert_nil hydrographics.to_h['geography']
    assert_nil hydrographics.to_h['previousLiquid']
  end

  test 'a dry row stored before the backfill has no distribution' do
    assert_nil Hydrographics.from_hash('code' => 0, 'distribution' => 0).to_h['distribution']
  end

  test 'the generator text is kept rather than the table text' do
    hydrographics = Hydrographics.from_hash(GENERATED.merge('distribution' => { 'roll' => 5, 'description' => 'Custom', 'effect' => 'Custom effect' }))

    assert_equal 'Custom', hydrographics.distribution_description
    assert_equal 'Custom effect', hydrographics.distribution_effect
  end

  test 'a dry world has no distribution or geography' do
    hash = Hydrographics.from_hash(GENERATED.merge('code' => 0, 'percentage' => 0)).to_h

    assert_nil hash['distribution']
    assert_nil hash['geography']
    assert_equal 'Molten Sodium', hash['liquid']
  end

  test 'setting the roll fills the description and effect from the WBH table' do
    hydrographics = Hydrographics.from_hash(GENERATED)
    hydrographics.distribution_roll = 9

    assert_equal({ 'roll' => 9, 'description' => 'Very Concentrated',
                   'effect' => 'Single very large major body: 90-95% of body coverage is in one body' },
                 hydrographics.distribution)
  end

  test 'clearing the roll clears the distribution' do
    hydrographics = Hydrographics.from_hash(GENERATED)
    hydrographics.distribution_roll = nil

    assert_nil hydrographics.distribution
  end

  test 'liquid label names a replaced liquid' do
    assert_equal 'Molten Sodium (was Water)', Hydrographics.from_hash(GENERATED).liquid_label
    assert_equal 'Water', Hydrographics.from_hash(GENERATED.merge('liquid' => 'Water', 'previousLiquid' => nil)).liquid_label
  end

  test 'editing the distribution on a planet stores the object' do
    planet = build_planet(GENERATED.dup)
    planet.update!(hydrographics_distribution: '7')

    assert_equal({ 'roll' => 7, 'description' => 'Skewed', 'effect' => 'Roughly 70-80% of surface coverage is in major bodies' },
                 planet.reload.data.dig('hydrographics', 'distribution'))
  end

  test 'geography and previous liquid can be edited' do
    planet = build_planet(GENERATED.dup)
    planet.update!(hydrographics_geography: 'land', hydrographics_previous_liquid: '')

    assert_equal 'land', planet.reload.hydrographics_geography
    assert_nil planet.hydrographics_previous_liquid
  end

  test 'editing liquid keeps the percentage' do
    planet = build_planet('code' => 7, 'percentage' => 71.4)
    planet.hydrographics_liquid = 'Ammonia'

    assert_in_delta 71.4, planet.hydrographics_percentage
  end

  test 'changing the code clears the percentage' do
    planet = build_planet('code' => 7, 'percentage' => 71.4)
    planet.hydrographics_code = 3

    assert_nil planet.hydrographics_percentage
  end

  test 'resubmitting the same code keeps the percentage' do
    planet = build_planet('code' => 7, 'percentage' => 71.4)
    planet.hydrographics_code = '7'

    assert_in_delta 71.4, planet.hydrographics_percentage
  end

  test 'hydrographics_coverage prefers the percentage over the range' do
    assert_equal '71.4%', hydrographics_coverage(Hydrographics.new(code: 7, percentage: 71.4))
    assert_equal '70%', hydrographics_coverage(Hydrographics.new(code: 7, percentage: 70.0))
    assert_equal '66%–75%', hydrographics_coverage(Hydrographics.new(code: 7))
  end

  test 'json emits percentage, null when absent' do
    [[build_planet('code' => 7, 'percentage' => 71.4), 71.4], [build_planet('code' => 7), nil]].each do |planet, expected|
      json = JSON.parse(ApplicationController.render(
        partial: 'stellar_objects/uwp_details', formats: [:json],
        locals: { stellar_object: planet, render_context: {} }
      ))
      assert json['hydrographics'].key?('percentage')
      expected.nil? ? assert_nil(json.dig('hydrographics', 'percentage')) : assert_in_delta(expected, json.dig('hydrographics', 'percentage'))
    end
  end
end
