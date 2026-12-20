require 'test_helper'

class FactionRelationshipsControllerTest < AuthenticatedIntegrationTest
  include BalkanisedWorldHelper

  setup do
    @world = import_factions(balkanise)
    @relationship = FactionRelationship.sole
  end

  test 'gets the forms' do
    get new_stellar_object_faction_relationship_url(@world)
    assert_response :success
    get edit_faction_relationship_url(@relationship)
    assert_response :success
  end

  test 'creates a relationship' do
    third = @world.factions.create!(population: 1, government_code: 1)
    post stellar_object_faction_relationships_url(@world), as: :turbo_stream, params: {
      faction_relationship: { faction_a_id: third.id, faction_b_id: bloc(@world, 1).id, code: 3 }
    }

    assert_response :success
    assert_equal 'I+III=3', FactionRelationship.last.profile
  end

  test 'rejects a faction of another world' do
    other = balkanise(stellar_objects(:planet_near_primary)).factions.create!(population: 1, government_code: 1)
    post stellar_object_faction_relationships_url(@world), as: :turbo_stream, params: {
      faction_relationship: { faction_a_id: bloc(@world, 1).id, faction_b_id: other.id, code: 3 }
    }

    assert_response :unprocessable_entity
  end

  test 'updates and deletes a relationship' do
    patch faction_relationship_url(@relationship), params: { faction_relationship: { code: 8, notes: 'Since 1100' } }, as: :turbo_stream
    assert_equal [8, 'Since 1100'], @relationship.reload.then { |r| [r.code, r.notes] }

    assert_difference('FactionRelationship.count', -1) { delete faction_relationship_url(@relationship), as: :turbo_stream }
  end
end
