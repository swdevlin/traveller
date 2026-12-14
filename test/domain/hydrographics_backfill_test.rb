# frozen_string_literal: true

require 'test_helper'

class HydrographicsBackfillTest < ActiveSupport::TestCase
  MIXED = { 'roll' => 5, 'description' => 'Mixed',
            'effect' => 'Mix of major and minor bodies: roughly 40-60% of body coverage is major' }.freeze
  CONVERTED = { 'code' => 7, 'percentage' => 73, 'geography' => 'land', 'liquid' => 'Water', 'previousLiquid' => nil,
                'distribution' => { 'roll' => 6, 'description' => 'Slightly Skewed', 'effect' => 'Generator text' } }.freeze
  LONG_AGO = Time.zone.local(2020, 1, 1)

  setup do
    @legacy_system = StarSystem.create!(name: 'Legacy', parsec: parsecs(:one))
    @converted_system = StarSystem.create!(name: 'Converted', parsec: parsecs(:two))
    legacy_star = create_star(@legacy_system)
    converted_star = create_star(@converted_system)

    @wet = create_world(legacy_star, 1.0, 'code' => 6, 'liquid' => 'Water', 'percentage' => 62, 'distribution' => 5)
    @dry = create_world(legacy_star, 2.0, 'code' => 0, 'liquid' => 'Water', 'distribution' => 0, 'geography' => 'ocean')
    @missing_keys = create_world(legacy_star, 3.0, 'code' => 4, 'distribution' => MIXED)
    @converted = create_world(converted_star, 1.0, CONVERTED)

    StarSystem.where(id: [@legacy_system.id, @converted_system.id]).update_all(updated_at: LONG_AGO)
  end

  def create_star(system)
    Star.create!(star_system: system, colour: 'Yellow', stellar_type: 'G', stellar_subtype: 2, luminosity: 'V')
  end

  # Written past the model, as the rows were stored before the new layout.
  def create_world(star, orbit, hydrographics)
    world = TerrestrialPlanet.create!(orbiting: star, orbit: orbit, size_code: '5', atmosphere_code: 6, hydrographics_code: 1)
    world.update_column(:data, world.data.merge('hydrographics' => hydrographics))
    world
  end

  def hydrographics(world) = world.reload.data['hydrographics']

  test 'converts every row to the generator layout, a batch at a time' do
    batches = 0
    HydrographicsBackfill.new(batch_size: 2).call { batches += 1 }

    assert_operator batches, :>, 1
    assert_equal({ 'code' => 6, 'liquid' => 'Water', 'percentage' => 62, 'distribution' => MIXED,
                   'geography' => nil, 'previousLiquid' => nil }, hydrographics(@wet))
    assert_equal({ 'code' => 0, 'liquid' => 'Water', 'distribution' => nil, 'geography' => nil, 'previousLiquid' => nil },
                 hydrographics(@dry))
    assert_equal({ 'code' => 4, 'distribution' => MIXED, 'geography' => nil, 'previousLiquid' => nil },
                 hydrographics(@missing_keys))
    assert_equal CONVERTED, hydrographics(@converted)
  end

  test 'touches only the systems whose worlds changed' do
    HydrographicsBackfill.new.call

    assert_operator @legacy_system.reload.updated_at, :>, LONG_AGO
    assert_equal LONG_AGO, @converted_system.reload.updated_at
  end

  test 'a second run converts nothing' do
    first = HydrographicsBackfill.new(batch_size: 3).call
    second = HydrographicsBackfill.new(batch_size: 3).call

    # At least the three legacy worlds; the stellar object fixtures carry hydrographics too.
    assert_operator first[:converted], :>=, 3
    assert_equal 0, second[:converted]
    assert_equal first[:scanned], second[:scanned]
  end

  test 'converted rows read through the model' do
    HydrographicsBackfill.new.call

    assert_equal 5, @wet.reload.hydrographics_distribution
    assert_equal 'Mixed', @wet.hydrographics.distribution_description
    assert_nil @dry.reload.hydrographics_distribution
  end
end
