json.count @pagy.count
json.page  @pagy.page
json.pages @pagy.pages
json.nations @nations do |nation|
  nation.association(:parent).target = @faction
  nation.association(:stellar_object).target = @faction.stellar_object
  json.designation     nation.designation
  json.name            nation.name
  json.display_name    nation.display_name
  json.population      nation.population
  json.tech_level      nation.tech_level_code
  json.capital         @capitals[nation.id]&.name
  json.per_capita_gwp  nation.per_capita_gwp
  json.hosts_starport  nation.starport_host?
end
