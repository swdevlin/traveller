# frozen_string_literal: true

require 'test_helper'

class T5ExtensionMapperTest < ActiveSupport::TestCase
  EFATE = { 'UWP' => 'A646930-D', '{Ix}' => '{ 5 }', '(Ex)' => '(B8H+1)', '[Cx]' => '[4E18]' }.freeze

  def mapper(overrides = {})
    T5ExtensionMapper.new(EFATE.merge(overrides))
  end

  test 'maps all three extensions' do
    assert_equal({ 'importance' => 5, 'resourceFactor' => 11, 'labourFactor' => 8, 'infrastructure' => 17, 'efficiency' => 1 },
      mapper.economics)
    assert_equal({ 'diversity' => 4, 'xenophilia' => 14, 'uniqueness' => 1, 'symbology' => 8 }, mapper.culture)
  end

  test 'reads digits above H as eHex, which has no I or O' do
    assert_equal 18, mapper('(Ex)' => '(B8J+1)').economics['infrastructure']
    assert_equal 20, mapper('[Cx]' => '[4E1L]').culture['symbology']
  end

  test 'efficiency of 0 becomes 1 and negative efficiency is kept' do
    assert_equal 1, mapper('(Ex)' => '(B8H+0)').economics['efficiency']
    assert_equal(-3, mapper('(Ex)' => '(B8H-3)').economics['efficiency'])
  end

  test 'uniqueness converts back to the strangeness it came from' do
    (1..10).each do |strangeness|
      digit = HexDigit.hex_digit(strangeness)
      uniqueness = mapper('[Cx]' => "[4E#{digit}8]").culture['uniqueness']

      assert_equal strangeness, (uniqueness * 2 / 3r).ceil
      assert_operator (uniqueness + 1) * 2 / 3r, :>, strangeness, 'Expected the higher of the possible values'
    end
  end

  test 'culture outside the trait limits is moved to the nearest' do
    assert_equal({ 'diversity' => 1, 'xenophilia' => 17, 'uniqueness' => 18, 'symbology' => 21 },
      mapper('[Cx]' => '[0ZZZ]').culture)
  end

  test 'an unreadable extension is left out without losing the others' do
    assert_equal({ 'importance' => 5 }, mapper('(Ex)' => '(???+?)').economics)
    assert_equal %w[resourceFactor labourFactor infrastructure efficiency], mapper('{Ix}' => nil).economics.keys
    assert_nil mapper('{Ix}' => '', '(Ex)' => '').economics
    assert_nil mapper('[Cx]' => '[4E1]').culture
  end

  test 'an unpopulated world has neither' do
    unpopulated = mapper('UWP' => 'X646000-0', '[Cx]' => '[0000]')

    assert_nil unpopulated.economics
    assert_nil unpopulated.culture
  end
end
