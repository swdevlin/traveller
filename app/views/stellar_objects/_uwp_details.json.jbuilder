render_context = local_assigns[:render_context] || {}

governments_by_code = render_context[:governments_by_code] || Government.all.index_by(&:code)
tech_levels_by_code = render_context[:tech_levels_by_code] || TechLevel.all.index_by(&:code)

gov       = stellar_object.government_code.present? ? governments_by_code[stellar_object.government_code] : nil
law_index = render_context[:law_levels_by_code] || LawLevel.all.index_by(&:code)

sp_code = stellar_object.starport_code.presence || 'X'
sp      = StellarObjectsHelper::STARPORT_DATA[sp_code] || StellarObjectsHelper::STARPORT_DATA['X']
json.starport do
  json.label      'Starport'
  json.code       sp_code
  json.quality    sp[:quality]
  json.fuel       sp[:fuel]
  json.facilities sp[:facilities]
end

json.size_detail do
  json.label       'Size'
  json.code        stellar_object.size_code
  json.description StellarObjectsHelper::SIZE_DESCRIPTIONS[stellar_object.size_code]
end

atm      = stellar_object.atmosphere
atm_code = stellar_object.atmosphere_code
json.atmosphere do
  json.merge! (atm&.to_h || {}).slice('bar', 'code', 'gases', 'taint', 'density', 'gasType',
                                       'subtype', 'irritant', 'hazardCode', 'composition', 'characteristic')

  # Enriched fields for API consumers (Foundry plugin, etc.)
  json.label       'Atmosphere'
  json.description StellarObjectsHelper::ATMOSPHERE_DESCRIPTIONS[atm_code]
  json.survival_requirement do
    json.label 'Survival Requirement'
    json.value atmosphere_survival_requirement(atm_code, tainted: stellar_object.atmosphere_taint_code.present?)
  end
  tc = stellar_object.atmosphere_taint_code
  if tc.present?
    sev = stellar_object.atmosphere_taint_severity
    per = stellar_object.atmosphere_taint_persistence
    json.taint_detail do
      json.label       'Irritant'
      json.code        tc
      json.description StellarObjectsHelper::TAINT_DESCRIPTIONS[tc]
      if sev.present?
        json.severity do
          json.label       'Severity'
          json.code        sev
          json.description StellarObjectsHelper::TAINT_SEVERITY_DESCRIPTIONS[sev]
        end
      end
      if per.present?
        json.persistence do
          json.label       'Persistence'
          json.code        per
          json.description StellarObjectsHelper::TAINT_PERSISTENCE_DESCRIPTIONS[per]
        end
      end
    end
  end
end

hydro_code = stellar_object.hydrographics_code
json.hydrographics do
  json.label       'Hydrographics'
  json.code        hydro_code
  json.description StellarObjectsHelper::HYDROGRAPHICS_DESCRIPTIONS[hydro_code]
  json.percentage  stellar_object.hydrographics_percentage
  # Each key is set even when empty, so the raw stored values (already written above, snake_cased) are replaced and a
  # row converted by the backfill reads the same as one that isn't yet.
  hyd = stellar_object.hydrographics
  wet = hyd&.wet?
  json.liquid(wet && hyd.liquid.present? ? { label: 'Liquid', value: hyd.liquid_label } : nil)
  json.previous_liquid hyd&.previous_liquid
  json.geography wet ? hyd.geography : nil
  if hyd&.distribution.present?
    json.distribution do
      json.label       'Distribution'
      json.code        hyd.distribution_roll
      json.roll        hyd.distribution_roll
      json.description hyd.distribution_description
      json.effect      hyd.distribution_effect
    end
  else
    json.distribution nil
  end
end

cities = nil
if stellar_object.respond_to?(:cities)
  city_counts = render_context[:city_counts_by_stellar_object_id]
  if city_counts
    json.city_count city_counts.fetch(stellar_object.id, 0)
  else
    cities = stellar_object.cities.order(population: :desc, id: :asc).to_a
    json.city_count cities.size
  end
end

if stellar_object.is_a?(PlanetoidBelt)
  planetoid_counts = render_context[:planetoid_counts_by_belt_id]
  json.planetoid_count planetoid_counts ? planetoid_counts.fetch(stellar_object.id, 0) : stellar_object.significant_bodies.count
end

pop_code = stellar_object.population_code
json.population do
  json.label 'Population'
  json.code  pop_code
  json.range StellarObjectsHelper::POPULATION_RANGES[pop_code]
  if stellar_object.census_population.present?
    json.census_population do
      json.label 'Census Population'
      json.value stellar_object.census_population
    end
  end
  cr = stellar_object.population_concentration_rating
  if cr.present?
    json.concentration_rating do
      json.label       'Concentration Rating'
      json.code        cr
      json.description StellarObjectsHelper::CONCENTRATION_RATING_DESCRIPTIONS[cr.to_i]
    end
  end
  if stellar_object.population_urbanization_percentage.present?
    json.urbanization_percentage do
      json.label 'Urbanization %'
      json.value stellar_object.population_urbanization_percentage
    end
  end
  if stellar_object.total_urban_population.present?
    json.urban_population do
      json.label 'Urban Population'
      json.value stellar_object.total_urban_population
    end
  end
  if stellar_object.population_major_cities.present?
    json.major_cities do
      json.label 'Major Cities'
      json.value stellar_object.population_major_cities
    end
  end
  if cities
    json.cities cities.each_with_index.to_a do |(city, index)|
      json.partial! 'api/stellar_objects/city', city: city, position: index + 1
    end
  end
  if stellar_object.population_major_city_population.present?
    json.major_city_population do
      json.label 'Major City Population'
      json.value stellar_object.population_major_city_population
    end
  end
  if stellar_object.respond_to?(:native_sophont)
    json.native_sophont do
      json.label 'Native Sophont'
      json.value stellar_object.native_sophont
    end
    json.extinct_sophont do
      json.label 'Extinct Sophont'
      json.value stellar_object.extinct_sophont
    end
  end
  if stellar_object.respond_to?(:population_diversity)
    traits = StellarObjectsHelper::CULTURE_TRAIT_DATA.filter_map do |t|
      val = stellar_object.send(t[:getter])
      next unless val.present?
      CultureTraitDm.detail(t, val)
    end
    if traits.any?
      json.culture do
        json.label  'Culture'
        json.traits traits
      end
    end
  end
  if stellar_object.respond_to?(:habitability_rating)
    json.biological_data do
      json.label 'Biological Data'
      if stellar_object.habitability_rating.present?
        json.habitability_rating do
          json.label       'Habitability Rating'
          json.code        stellar_object.habitability_rating
          json.description StellarObjectsHelper::HABITABILITY_RATING_DESCRIPTIONS[stellar_object.habitability_rating]
        end
      end
      if stellar_object.biomass_rating.present?
        json.biomass_rating do
          json.label 'Biomass Rating'
          json.value stellar_object.biomass_rating
        end
      end
      if stellar_object.biodiversity_rating.present?
        json.biodiversity_rating do
          json.label       'Biodiversity Rating'
          json.code        stellar_object.biodiversity_rating
          json.description biodiversity_description(stellar_object.biodiversity_rating)
        end
      end
      if stellar_object.biocomplexity_rating.present?
        json.biocomplexity_rating do
          json.label       'Biocomplexity Rating'
          json.code        stellar_object.biocomplexity_rating
          json.description StellarObjectsHelper::BIOCOMPLEXITY_DESCRIPTIONS[stellar_object.biocomplexity_rating]
        end
      end
      if stellar_object.resource_rating.present?
        json.resource_rating do
          json.label       'Resource Rating'
          json.code        stellar_object.resource_rating
          json.description StellarObjectsHelper::RESOURCE_RATING_DESCRIPTIONS[stellar_object.resource_rating]
        end
      end
    end
  end
end

json.government do
  json.partial! 'stellar_objects/government_detail', stellar_object: stellar_object, gov: gov
  if stellar_object.balkanised?
    json.partial! 'api/factions', stellar_object: stellar_object, governments_by_code: governments_by_code,
                                  law_index: law_index, tl_index: tech_levels_by_code
  end
end

json.law_level do
  json.partial! 'stellar_objects/law_level_detail', stellar_object: stellar_object, law_index: law_index
end

json.tech_level do
  json.partial! 'stellar_objects/tech_level_detail', stellar_object: stellar_object, tl_index: tech_levels_by_code
end

econ = stellar_object.data&.dig('economics')
if econ.present?
  json.economics do
    json.label 'Economics'
    if stellar_object.world_trade_number.present?
      json.world_trade_number do
        json.label 'World Trade Number'
        json.value stellar_object.world_trade_number
      end
    end
    if stellar_object.importance.present?
      json.importance do
        json.label 'Importance'
        json.value stellar_object.importance
      end
    end
    if stellar_object.development_score.present?
      json.development_score do
        json.label 'Development Score'
        json.value stellar_object.development_score
      end
    end
    if stellar_object.per_capita_gwp.present?
      json.per_capita_gwp do
        json.label 'Per Capita GWP'
        json.value stellar_object.per_capita_gwp
      end
    end
    if stellar_object.total_gwp.present?
      json.total_gwp do
        json.label 'Total GWP'
        json.value stellar_object.total_gwp
      end
    end
    if stellar_object.infrastructure.present?
      json.infrastructure do
        json.label 'Infrastructure'
        json.value stellar_object.infrastructure
      end
    end
    if stellar_object.resource_units.present?
      json.resource_units do
        json.label 'Resource Units'
        json.value stellar_object.resource_units
      end
    end
    if stellar_object.resource_factor.present?
      json.resource_factor do
        json.label 'Resource Factor'
        json.value stellar_object.resource_factor
      end
    end
    if stellar_object.labour_factor.present?
      json.labour_factor do
        json.label 'Labour Factor'
        json.value stellar_object.labour_factor
      end
    end
    if stellar_object.efficiency.present?
      json.efficiency do
        json.label 'Efficiency'
        json.value stellar_object.efficiency
      end
    end
    if stellar_object.inequality_rating.present?
      json.inequality_rating do
        json.label 'Inequality Rating'
        json.value stellar_object.inequality_rating
      end
    end
    if stellar_object.tariff_regime.present?
      json.tariff_regime do
        json.label 'Tariff Regime'
        json.value stellar_object.tariff_regime
      end
    end
    if stellar_object.tariff_rate.present?
      json.tariff_rate do
        json.label 'Tariff Rate'
        json.value stellar_object.tariff_rate
      end
    end
  end
end
