require 'test_helper'

class FactionsMarkdownTest < ActiveSupport::TestCase
  include BalkanisedWorldHelper

  setup do
    Government.find_or_create_by!(code: 7) { |government| government.government_type = 'Balkanisation' }
    @world = import_factions(balkanise, nations_in_first: 12)
    bloc(@world, 1).update!(player_notes: 'Open', referee_notes: 'Secret')
  end

  test 'lists factions, relationships and the largest nations' do
    markdown = TerrestrialPlanetMarkdownPresenter.new(@world).render

    assert_includes markdown, '| I-B-G | Faction I |'
    assert_includes markdown, '| I+II=6 | Uprising |'
    assert_includes markdown, 'The 10 largest of 12 nations:'
    assert_includes markdown, 'Open'
  end

  test 'leaves out referee notes for anyone but the referee' do
    assert_not_includes TerrestrialPlanetMarkdownPresenter.new(@world).render, 'Secret'
  end

  test 'has no factions once the world has one government' do
    @world.update!(government_code: 1)

    assert_not_includes TerrestrialPlanetMarkdownPresenter.new(@world).render, '## Factions'
  end
end
