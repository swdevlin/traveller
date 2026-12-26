# frozen_string_literal: true

# The factions, nations and relationships of a world, loaded in two queries however many there are. A world can have
# hundreds of nations, so anything listing factions goes through this instead of asking each faction for its own.
class BalkanisedWorld
  LISTED_NATIONS = 10

  attr_reader :blocs, :relationships

  def initialize(world)
    @world = world
    load_factions
    load_relationships
  end

  def any? = blocs.any?
  def none? = blocs.none?

  def starport_nation = @factions.find(&:starport_host?)

  # Every nation of a faction, largest first.
  def nations_of(bloc) = bloc.nations.sort_by { |nation| [-nation.population, nation.position] }

  def largest_nations_of(bloc) = nations_of(bloc).first(LISTED_NATIONS)

  private

  def load_factions
    @factions = @world.factions.in_order.to_a
    by_parent = @factions.group_by(&:parent_id)
    @blocs = by_parent.fetch(nil, [])
    @blocs.each do |bloc|
      nations = by_parent.fetch(bloc.id, [])
      nations.each { |nation| nation.association(:parent).target = bloc }
      bloc.association(:nations).target = nations
    end
  end

  def load_relationships
    by_id = @blocs.index_by(&:id)
    @relationships = FactionRelationship.where(faction_a_id: by_id.keys).to_a
    @relationships.each do |relationship|
      relationship.association(:faction_a).target = by_id[relationship.faction_a_id]
      relationship.association(:faction_b).target = by_id[relationship.faction_b_id]
    end
    @relationships.sort_by! { |relationship| [relationship.faction_a.position, relationship.faction_b.position] }
  end
end
