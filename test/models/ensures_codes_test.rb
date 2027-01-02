require 'test_helper'

class EnsuresCodesTest < ActiveSupport::TestCase
  test 'adds missing codes and leaves existing ones alone' do
    Allegiance.create!(code: 'ZzA', name: 'Known already')

    Allegiance.ensure_codes(['ZzB', 'ZzA', nil, '', 'ZzB'])

    assert_equal({ 'ZzA' => 'Known already', 'ZzB' => 'ZzB' }, Allegiance.where('code LIKE ?', 'Zz%').pluck(:code, :name).to_h)
  end

  test 'does nothing without any codes' do
    assert_no_difference('Allegiance.count') { Allegiance.ensure_codes([nil, '']) }
  end

  test 'finds a code, adding it if it is missing' do
    added = Allegiance.find_or_ensure_code('ZzC')

    assert_equal 'ZzC', added.name
    assert_equal added, Allegiance.find_or_ensure_code('ZzC')
  end

  test 'a code that another job adds after the lookup is used rather than raising' do
    existing = Allegiance.create!(code: 'ZzD', name: 'Added by another job')
    lookups = 0
    Allegiance.define_singleton_method(:find_by) { |*args, **options| (lookups += 1) == 1 ? nil : super(*args, **options) }

    assert_equal existing, Allegiance.find_or_ensure_code('ZzD')
  ensure
    Allegiance.singleton_class.remove_method(:find_by)
  end

  test 'the T5 import adds the allegiances and travel zones it mentions' do
    parser = T5TabDelimitedParser.new([{ 'Allegiance' => 'ZzE', 'Zone' => 'Zq' }, { 'Allegiance' => 'ZzE', 'Zone' => '' }])

    2.times { parser.ensure_allegiances && parser.ensure_travel_zones }

    assert Allegiance.exists?(code: 'ZzE', name: 'ZzE')
    assert TravelZone.exists?(code: 'Zq', name: 'Zq', colour: TravelZone::DEFAULT_COLOUR)
  end
end
