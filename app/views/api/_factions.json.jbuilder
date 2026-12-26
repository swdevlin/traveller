# The factions of a balkanised world, inside its government. A world can have hundreds of nations, so each faction gives
# how many it has and only the largest of them. A faction's government, laws and technology are given as the world's are.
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
  json.population do
    json.code          faction.population_code
    json.range         StellarObjectsHelper::POPULATION_RANGES[faction.population_code]
    json.count         faction.population
    json.share         faction.population_share&.round(4)
    cities = world.cities_of(faction)
    json.major_cities          cities.size
    json.major_city_population cities.sum(&:population)
    json.cities cities.first(BalkanisedWorld::LISTED_CITIES).each_with_index.to_a do |(city, index)|
      json.partial! 'api/stellar_objects/city', city: city, position: index + 1
      json.nation city.faction.designation
    end
  end
  json.culture do
    json.traits HasUwp::CULTURE_TRAIT_DATA.filter_map { |trait|
      value = faction.culture_trait(trait)
      CultureTraitDm.detail(trait, value) if value
    }
  end
  json.government do
    json.partial! 'stellar_objects/government_detail', stellar_object: faction, gov: governments_by_code[faction.government_code]
  end
  json.law_level do
    json.partial! 'stellar_objects/law_level_detail', stellar_object: faction, law_index: law_index
  end
  json.tech_level do
    json.partial! 'stellar_objects/tech_level_detail', stellar_object: faction, tl_index: tl_index
  end
  json.low_common_tech_level faction.low_common_tech_level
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
