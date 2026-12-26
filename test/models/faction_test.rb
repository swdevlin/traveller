require 'test_helper'

class FactionTest < ActiveSupport::TestCase
  include BalkanisedWorldHelper

  setup do
    @world = import_factions(balkanise)
    @first = bloc(@world, 1)
    @second = bloc(@world, 2)
  end

  test 'designations and profiles' do
    assert_equal 'I', @first.designation
    assert_equal 'I.II', @first.nations.in_order.second.designation
    assert_equal 'I-B-G', @first.profile
    assert_equal 'Faction I', @first.display_name
    assert_equal 'Nation I.I', @first.nations.in_order.first.display_name
  end

  test 'population code is the power of ten, and 1 for a handful of people' do
    codes = { 0 => 0, 7 => 1, 99 => 1, 100 => 2, 1_200_000 => 6 }
    codes.each { |population, code| assert_equal code, Faction.new(population: population).population_code }
  end

  test 'the major cities of a faction are those of its nations' do
    assert_equal 2, @first.major_cities.count
    assert_equal 1, @second.nations.first.major_cities.count
  end

  test 'a nation has the government, law and culture of its faction' do
    nation = @first.nations.first

    assert_equal 11, nation.government_code
    assert_equal 4, nation.law_level_code
    assert_equal({ 'diversity' => 5 }, nation.culture)
    assert_equal 9, nation.tech_level_code
  end

  test 'the host of the starport follows the law and tech levels of the world' do
    @world.update!(law_level_code: 2, tech_level_code: 14)
    host = Faction.find(@second.nations.first.id)

    assert_equal [2, 14], [host.law_level_code, host.tech_level_code]
    assert_equal [2, 14], [host.parent.law_level_code, host.parent.tech_level_code]
    assert_equal 4, @first.reload.law_level_code
  end

  test 'moving the starport to another faction swaps the law level but not the tech level' do
    old_host = @second.nations.first
    @first.nations.first.host_starport!

    world = StellarObject.find(@world.id)
    assert_equal 4, world.law_level_code
    assert_equal 12, world.tech_level_code
    assert_equal '4', world.uwp[6]
    assert_equal @first.nations.first, world.starport_nation
    assert_equal 9, Faction.find(@second.id).law_level_code
    assert_equal 12, Faction.find(old_host.id).tech_level_code
  end

  test 'moving the starport within a faction leaves the law level alone' do
    @first.nations.in_order.first.host_starport!
    Faction.find(@first.nations.in_order.second.id).host_starport!

    world = StellarObject.find(@world.id)
    assert_equal 4, world.law_level_code
    assert_equal 'I.II', world.starport_nation.designation
  end

  test 'a faction cannot host the starport itself' do
    assert_raises(ArgumentError) { @first.host_starport! }
  end

  test 'a world has at most one starport host' do
    assert_raises(ActiveRecord::RecordNotUnique) do
      Faction.transaction(requires_new: true) { @first.nations.first.update_columns(starport_host: true) }
    end
  end

  test 'new factions and nations take the next position' do
    assert_equal 3, @world.factions.create!(population: 5, government_code: 1).position
    assert_equal 'II.II', @world.factions.create!(population: 5, parent: @second).designation
  end

  test 'a nation must be in a faction of the same world' do
    nation = @world.factions.new(population: 1, parent: @first.nations.first)

    assert_not nation.valid?
    assert_includes nation.errors[:parent_id], 'must be a faction of this world'
  end

  # The maps are cached against the world's updated_at, and those of the system and sector above it.
  test 'changing factions, nations and relationships leaves the world alone' do
    stale = 1.day.ago.change(usec: 0)
    @world.update_columns(updated_at: stale)

    FactionRelationship.first.update!(code: 9)
    @first.update!(name: 'The League')
    @first.nations.first.update!(name: 'Zenobia')
    @first.nations.first.destroy!
    @first.destroy!
    @world.factions.create!(population: 1, government_code: 1)

    assert_equal stale, @world.reload.updated_at
  end

  test 'a world is balkanised only with Government 7 and people on it' do
    assert @world.balkanised?
    assert_not @world.tap { |world| world.government_code = 4 }.balkanised?
    @world.government_code = 7
    assert_not @world.tap { |world| world.population_code = 0 }.balkanised?
  end

  test 'changing the government keeps the factions' do
    assert_no_difference('Faction.count') { @world.update!(government_code: 4) }
  end

  test 'deleting a world without callbacks deletes its factions and relationships' do
    cities = @world.cities.ids
    Faction.where(stellar_object_id: @world.id).delete_all

    assert_equal 0, FactionRelationship.count
    assert_equal [nil], City.where(id: cities).distinct.pluck(:faction_id)
  end

  test 'a city can only be in a nation of its own world' do
    city = @world.cities.first

    assert_not city.update(faction: @first)
    assert_includes city.errors[:faction_id], 'must be a nation of this world'
    assert city.update(faction: @first.nations.first)
  end
end
