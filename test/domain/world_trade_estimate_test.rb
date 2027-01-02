require 'test_helper'

class WorldTradeEstimateTest < ActiveSupport::TestCase
  test 'an uninhabited world with no starport is as unimportant as a world can be' do
    estimate = WorldTradeEstimate.new(starport: 'X', population: '0', tech_level: '0', trade_codes: %w[Ba])

    assert_equal(-3, estimate.importance)
    assert_equal 0, estimate.world_trade_number
  end

  test 'a populous high technology world with bases' do
    estimate = WorldTradeEstimate.new(starport: 'A', population: '9', tech_level: 'G', trade_codes: %w[Hi In], bases: %w[N W])

    assert_equal 7, estimate.importance
    assert_equal 12, estimate.world_trade_number
  end

  test 'a corsair base does not count towards importance' do
    estimate = WorldTradeEstimate.new(starport: 'C', population: '7', tech_level: '9', bases: %w[C N])

    assert_equal 0, estimate.importance
    assert_equal 9, estimate.world_trade_number
  end
end
