require 'test_helper'

class FactionRelationshipTest < ActiveSupport::TestCase
  include BalkanisedWorldHelper

  setup do
    @world = import_factions(balkanise)
    @first = bloc(@world, 1)
    @second = bloc(@world, 2)
  end

  test 'profile and label' do
    relationship = FactionRelationship.sole

    assert_equal 'I+II=6', relationship.profile
    assert_equal 'Uprising', relationship.label
  end

  test 'the lower id is put first, so a pair cannot be recorded twice' do
    relationship = FactionRelationship.new(faction_a: @second, faction_b: @first, code: 1)

    assert_not relationship.valid?
    assert_equal [@first, @second], [relationship.faction_a, relationship.faction_b]
    assert relationship.errors.key?(:faction_b_id)
  end

  test 'a faction has no relationship with itself' do
    assert_not FactionRelationship.new(faction_a: @first, faction_b: @first, code: 1).valid?
  end

  test 'the code runs from 0 to 9' do
    relationship = FactionRelationship.sole

    assert_not relationship.update(code: 10)
    assert relationship.update(code: 0)
  end
end
