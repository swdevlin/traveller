# The factions of a balkanised world, inside its government. A world can have hundreds of nations, so each faction gives
# how many it has and only the largest of them.
world = BalkanisedWorld.new(stellar_object)

json.starport_nation world.starport_nation&.designation
json.factions world.blocs do |faction|
  json.designation  faction.designation
  json.name         faction.name
  json.display_name faction.display_name
  json.profile      faction.profile
  json.strength do
    json.code        faction.strength
    json.description Faction::STRENGTHS[faction.strength]
  end
  json.population       faction.population
  json.population_share faction.population_share&.round(4)
  json.government do
    json.code           faction.government_code
    json.type           governments_by_code[faction.government_code]&.government_type
    json.judicial       faction.government_judicial
    json.executive      faction.government_executive
    json.legislative    faction.government_legislative
    json.authority      faction.government_authority
    json.centralisation faction.government_centralisation
  end
  json.law_level             faction.law_level&.to_h
  json.tech_level            faction.tech_level&.to_h
  json.low_common_tech_level faction.low_common_tech_level
  json.culture               faction.culture
  json.economics do
    json.per_capita_gwp    faction.per_capita_gwp
    json.total_gwp         faction.total_gwp
    json.inequality_rating faction.inequality_rating
    json.development_score faction.development_score
  end
  json.hosts_starport faction.hosts_starport?
  json.partial! 'api/records', record: faction
  json.nation_count faction.nations.size
  json.nations world.largest_nations_of(faction) do |nation|
    json.designation           nation.designation
    json.name                  nation.name
    json.display_name          nation.display_name
    json.population            nation.population
    json.population_share      nation.population_share&.round(4)
    json.tech_level            nation.tech_level_code
    json.low_common_tech_level nation.low_common_tech_level
    json.per_capita_gwp        nation.per_capita_gwp
    json.development_score     nation.development_score
    json.hosts_starport        nation.starport_host?
    json.partial! 'api/records', record: nation
  end
end
json.relationships world.relationships do |relationship|
  json.factions    [relationship.faction_a.designation, relationship.faction_b.designation]
  json.profile     relationship.profile
  json.code        relationship.code
  json.label       relationship.label
  json.description relationship.description
  json.notes       relationship.notes
end
