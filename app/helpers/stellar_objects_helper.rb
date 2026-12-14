module StellarObjectsHelper
  SNAKE_KEYS = Concurrent::Map.new

  # The snake_case form of a generator data key. The same few hundred keys recur
  # in every object, and `underscore` is costly enough to show up when a system
  # with hundreds of bodies is rendered, so each is converted once.
  def self.snake_key(key)
    name = key.to_s
    SNAKE_KEYS.compute_if_absent(name) { name.underscore.freeze }
  end

  STARPORT_DATA = {
    'A' => { quality: 'Excellent', fuel: 'Refined fuel', facilities: 'Shipyard (all), Repair' },
    'B' => { quality: 'Good', fuel: 'Refined fuel', facilities: 'Shipyard (spacecraft), Repair' },
    'C' => { quality: 'Routine', fuel: 'Unrefined fuel', facilities: 'Shipyard (small craft), Repair' },
    'D' => { quality: 'Poor', fuel: 'Unrefined fuel', facilities: 'Limited Repair' },
    'E' => { quality: 'Frontier', fuel: 'None', facilities: 'None' },
    'X' => { quality: 'No Starport', fuel: 'None', facilities: 'None' }
  }.freeze

  def allegiance_badge(allegiance)
    return 'None' unless allegiance

    safe_join([allegiance.name, content_tag(:span, allegiance.code, class: 'identifier')])
  end

  def starport_summary(code)
    data = STARPORT_DATA[code]
    return nil unless data

    parts = [data[:quality]]
    parts << data[:fuel] unless data[:fuel] == 'None'
    parts << data[:facilities] unless data[:facilities] == 'None'
    parts.join('; ')
  end

  def format_credits(value)
    return '—' if value.blank?

    number_to_currency(value, unit: 'Cr', precision: 0)
  end

  FUEL_COST_TOOLTIP = 'refined · unrefined'
  UNREFINED_FUEL_ONLY_TOOLTIP = 'unrefined fuel only'

  # Plain-text figures, refined first then unrefined — used wherever the tooltip
  # from starport_fuel_cost_display isn't wanted (e.g. inside another safe_join).
  # A grade that isn't sold shows as a dash in its position rather than being
  # dropped, so the remaining figure can't be mistaken for the other grade.
  def starport_fuel_cost_summary(stellar_object)
    refined = stellar_object.refined_fuel_cost
    unrefined = stellar_object.unrefined_fuel_cost
    return '—' if refined.blank? && unrefined.blank?

    [format_credits(refined), format_credits(unrefined)].join(' · ')
  end

  # Same figures as starport_fuel_cost_summary, wrapped with a tooltip
  # explaining the refined/unrefined order — there's no dedicated help page
  # for every view this can appear on (e.g. the star system show page). When
  # the dash stands in for refined fuel specifically, the tooltip explains that
  # the starport sells unrefined fuel only instead.
  def starport_fuel_cost_display(stellar_object)
    tooltip = if stellar_object.refined_fuel_cost.blank? && stellar_object.unrefined_fuel_cost.present?
                UNREFINED_FUEL_ONLY_TOOLTIP
    else
                FUEL_COST_TOOLTIP
    end

    tag.span(starport_fuel_cost_summary(stellar_object), title: tooltip, class: 'cursor-help')
  end

  def starport_costs_summary(stellar_object)
    return '—' if stellar_object.berthing_cost.blank? && stellar_object.refined_fuel_cost.blank? && stellar_object.unrefined_fuel_cost.blank?

    safe_join([
      "Berthing #{format_credits(stellar_object.berthing_cost)}",
      tag.br,
      'Fuel ',
      starport_fuel_cost_display(stellar_object)
    ])
  end

  SHIPYARD_CAPABILITIES = {
    'starships' => 'Starships',
    'spacecraft' => 'Spacecraft',
    'smallCraft' => 'Small craft',
    'none' => 'None'
  }.freeze

  def shipyard_capability_label(value)
    SHIPYARD_CAPABILITIES.fetch(value, value.to_s.humanize)
  end

  def format_tons(value)
    "#{number_with_delimiter(value)} tons"
  end

  def gas_giant_size_description(code)
    GasGiant::SIZES[code] || code
  end

  # Converts Kelvin to Celsius
  def kelvin_to_celsius(kelvin)
    return nil if kelvin.nil?

    kelvin - StellarConstants::KELVIN_TO_CELSIUS_OFFSET
  end

  # Formats temperature in Celsius with appropriate precision
  def format_temperature_celsius(kelvin)
    return nil if kelvin.nil?

    celsius = kelvin_to_celsius(kelvin)
    number_with_precision(celsius, precision: 0)
  end

  def temperature_label(temperature)
    return '' if temperature.nil?
    if temperature > 313.15
      'Hot'
    elsif temperature < 273.15
      'Freezing'
    end
  end

  include JumpShadowMath

  def format_importance(value)
    return nil if value.nil?

    value >= 0 ? "+#{value}" : value.to_s
  end

  def format_gwp(value)
    return nil if value.nil?

    number_to_human(value, units: { thousand: 'K', million: 'M', billion: 'B', trillion: 'Tr' }, precision: 2)
  end

  BIOMASS_DESCRIPTIONS = {
    0 => 'None',
    1 => 'Trace',
    2 => 'Very low',
    3 => 'Low',
    4 => 'Moderate-low',
    5 => 'Moderate',
    6 => 'Moderate-high',
    7 => 'High',
    8 => 'Very high',
    9 => 'Abundant',
    10 => 'Garden world'
  }.freeze
  # Beyond a garden world: more than pre-human Terra.
  HYPER_ABUNDANT_BIOMASS = 'Hyper-abundant'

  def biomass_description(rating)
    return nil if rating.nil?

    BIOMASS_DESCRIPTIONS.fetch(rating.clamp(0..), HYPER_ABUNDANT_BIOMASS)
  end

  # Each point of compatibility is a tenth of the world's life that visitors can safely eat.
  COMPATIBILITY_PERCENT_PER_POINT = 10
  FULL_COMPATIBILITY_PERCENT = 100

  def compatibility_description(rating)
    return nil if rating.nil?

    "#{(rating * COMPATIBILITY_PERCENT_PER_POINT).clamp(0, FULL_COMPATIBILITY_PERCENT)}%"
  end

  def biodiversity_description(rating)
    return nil if rating.nil?

    if rating >= 10
      'Complexity equivalent to pre-human Terra'
    elsif rating < 3
      'Very uniform biosphere'
    else
      'Moderate species diversity'
    end
  end

  HABITABILITY_RATING_DESCRIPTIONS = {
    0 => 'Actively hostile world: not survivable without specialised equipment',
    1 => 'Barely habitable world: full protective equipment often needed',
    2 => 'Barely habitable world: full protective equipment often needed',
    3 => 'Marginally survivable world with proper equipment',
    4 => 'Marginally survivable world with proper equipment',
    5 => 'Marginally survivable world with proper equipment',
    6 => 'Regionally habitable world: may require acclimation',
    7 => 'Regionally habitable world: may require acclimation',
    8 => 'Suitable for human habitation with minimal equipment or acclimation',
    9 => 'Suitable for human habitation with minimal equipment or acclimation',
    10 => 'Terra-equivalent garden world'
  }.freeze

  def habitability_rating_description(rating)
    return nil if rating.nil?

    HABITABILITY_RATING_DESCRIPTIONS[rating]
  end

  # Kept in sync by hand with frontend/starmap/src/Traveller/Lifeforms.elm's
  # habitabilityColour, since Rails and Elm render habitability maps independently.
  HABITABILITY_COLOURS_LIGHT = {
    0 => '#deb6af',
    1 => '#debfaf', 2 => '#debfaf',
    3 => '#ded0af', 4 => '#ded0af', 5 => '#ded0af',
    6 => '#cfdeaf', 7 => '#cfdeaf',
    8 => '#afdeb1', 9 => '#afdeb1',
    10 => '#afdecd'
  }.freeze

  HABITABILITY_COLOURS_DARK = {
    0 => '#61352e',
    1 => '#613f2e', 2 => '#613f2e',
    3 => '#61522e', 4 => '#61522e', 5 => '#61522e',
    6 => '#50612e', 7 => '#50612e',
    8 => '#2e612f', 9 => '#2e612f',
    10 => '#2e614e'
  }.freeze

  def self.habitability_colour(rating, light:)
    return nil if rating.nil?

    palette = light ? HABITABILITY_COLOURS_LIGHT : HABITABILITY_COLOURS_DARK
    palette[rating.to_i.clamp(0, 10)]
  end

  RESOURCE_RATING_DESCRIPTIONS = {
    2 => 'No economically extractable resources',
    3 => 'Marginal at best',
    4 => 'Marginal at best',
    5 => 'Marginal at best',
    6 => 'Worthwhile with considerable effort',
    7 => 'Worthwhile with considerable effort',
    8 => 'Worthwhile with considerable effort',
    9 => 'Priority target',
    10 => 'Priority target',
    11 => 'Liable to experience a resource rush',
    12 => 'Liable to experience a resource rush'
  }.freeze

  def resource_rating_description(rating)
    return nil if rating.nil?

    RESOURCE_RATING_DESCRIPTIONS[rating]
  end

  BIOCOMPLEXITY_DESCRIPTIONS = {
    1 => 'Primitive single-cell organisms',
    2 => 'Advanced cellular organisms',
    3 => 'Primitive multicellular organisms',
    4 => 'Differentiated multicellular organisms',
    5 => 'Complex multicellular organisms',
    6 => 'Advanced multicellular organisms',
    7 => 'Socially advanced organisms',
    8 => 'Mentally advanced organisms',
    9 => 'Extant or extinct sophonts',
    10 => 'Ecosystem-wide superorganisms'
  }.freeze

  def biocomplexity_description(rating)
    return nil if rating.nil?

    BIOCOMPLEXITY_DESCRIPTIONS[rating]
  end

  POPULATION_RANGES = {
    0 => '0',
    1 => '1 – 99',
    2 => '100 – 999',
    3 => '1,000 – 9,999',
    4 => '10,000 – 99,999',
    5 => '100,000 – 999,999',
    6 => '1,000,000 – 9,999,999',
    7 => '10,000,000 – 99,999,999',
    8 => '100,000,000 – 999,999,999',
    9 => '1,000,000,000 – 9,999,999,999',
    10 => '10,000,000,000 – 99,999,999,999',
    11 => '100,000,000,000 – 999,999,999,999',
    12 => '1,000,000,000,000 – 9,999,999,999,999'
  }.freeze

  def population_range(code)
    return nil if code.nil?

    POPULATION_RANGES[code.to_i]
  end

  def population_display(code, census_population)
    return number_with_delimiter(census_population) if census_population.present?

    population_range(code)
  end

  CONCENTRATION_RATING_DESCRIPTIONS = {
    0 => 'Extremely Dispersed',
    1 => 'Highly Dispersed',
    2 => 'Moderately Dispersed',
    3 => 'Partially Dispersed',
    4 => 'Slightly Dispersed',
    5 => 'Slightly Concentrated',
    6 => 'Partially Concentrated',
    7 => 'Moderately Concentrated',
    8 => 'Highly Concentrated',
    9 => 'Extremely Concentrated'
  }.freeze

  def concentration_rating_description(rating)
    return nil if rating.nil?

    CONCENTRATION_RATING_DESCRIPTIONS[rating.to_i]
  end

  STARPORT_CODES = {
    'A' => 'Excellent',
    'B' => 'Good',
    'C' => 'Routine',
    'D' => 'Poor',
    'E' => 'Frontier',
    'X' => 'None'
  }.freeze

  SIZE_DESCRIPTIONS = {
    '0' => 'Belt',
    'S' => '600 km',
    '1' => '1,600 km',
    '2' => '3,200 km',
    '3' => '4,800 km',
    '4' => '6,400 km',
    '5' => '8,000 km',
    '6' => '9,600 km',
    '7' => '11,200 km',
    '8' => '12,800 km',
    '9' => '14,400 km',
    'A' => '16,000 km',
    'B' => '17,600 km',
    'C' => '19,200 km',
    'D' => '20,800 km',
    'E' => '22,400 km',
    'F' => '24,000 km'
  }.freeze

  ATMOSPHERE_DESCRIPTIONS = {
    0 => 'None',
    1 => 'Trace',
    2 => 'Very Thin',
    3 => 'Very Thin',
    4 => 'Thin',
    5 => 'Thin',
    6 => 'Standard',
    7 => 'Standard',
    8 => 'Dense',
    9 => 'Dense',
    10 => 'Exotic',
    11 => 'Corrosive',
    12 => 'Insidious',
    13 => 'Very Dense',
    14 => 'Low',
    15 => 'Unusual',
    16 => 'Gas, Helium',
    17 => 'Gas, Hydrogen'
  }.freeze

  def atmosphere_description(code)
    return nil if code.nil?

    ATMOSPHERE_DESCRIPTIONS[code]
  end

  ATMOSPHERE_SURVIVAL_REQUIREMENTS = {
    0 => 'Vacc Suit',
    1 => 'Vacc Suit',
    2 => 'Respirator',
    3 => 'Respirator',
    4 => 'None',
    5 => 'None',
    6 => 'None',
    7 => 'None',
    8 => 'None',
    9 => 'None',
    10 => 'Air Supply',
    11 => 'Vacc Suit',
    12 => 'HEV Suit',
    13 => 'None',
    14 => 'Respirator',
    15 => 'Varies',
    16 => 'HEV Suit',
    17 => 'Not Survivable'
  }.freeze

  def atmosphere_survival_requirement(code, tainted: false)
    return 'None' if code.nil?

    base = ATMOSPHERE_SURVIVAL_REQUIREMENTS[code] || 'None'
    return base unless tainted

    case base
    when 'None' then 'Filter Mask'
    when 'Respirator' then 'Respirator + Filter'
    else base
    end
  end

  TAINT_DESCRIPTIONS = {
    'L' => 'Low Oxygen',
    'R' => 'Radioactive',
    'B' => 'Biological',
    'G' => 'Gas Mix',
    'P' => 'Particulates',
    'S' => 'Sulphur Compounds',
    'H' => 'High Oxygen'
  }.freeze

  def taint_description(code)
    return if code.blank?

    TAINT_DESCRIPTIONS[code]
  end

  INSIDIOUS_HAZARD_DESCRIPTIONS = {
    'B' => 'Biologic',
    'R' => 'Radioactivity',
    'G' => 'Gas Mix',
    'T' => 'Temperature'
  }.freeze

  def insidious_hazard_description(code)
    return if code.blank?

    INSIDIOUS_HAZARD_DESCRIPTIONS[code]
  end

  HYDROGRAPHICS_DESCRIPTIONS = {
    0 => '0%–5%',
    1 => '6%–15%',
    2 => '16%–25%',
    3 => '26%–35%',
    4 => '36%–45%',
    5 => '46%–55%',
    6 => '56%–65%',
    7 => '66%–75%',
    8 => '76%–85%',
    9 => '86%–95%',
    10 => '96%–100%'
  }.freeze

  def hydrographics_description(code)
    return if code.blank?

    HYDROGRAPHICS_DESCRIPTIONS[code]
  end

  # Exact coverage when the generator supplied one, otherwise the code's range
  def hydrographics_coverage(hydrographics)
    return if hydrographics.blank?

    if hydrographics.percentage.present?
      number_to_percentage(hydrographics.percentage, precision: 1, strip_insignificant_zeros: true)
    else
      hydrographics_description(hydrographics.code)
    end
  end

  HYDROGRAPHICS_DISTRIBUTION_DESCRIPTIONS = Hydrographics::DISTRIBUTIONS.transform_values { |entry| entry[:description] }.freeze

  # The generator's geography: the liquid surrounds the land (World Ocean) or the land surrounds the liquid (World Continent).
  HYDROGRAPHICS_GEOGRAPHY_LABELS = { 'ocean' => 'World Ocean', 'land' => 'World Continent' }.freeze

  def hydrographics_geography_label(geography)
    return if geography.blank?

    HYDROGRAPHICS_GEOGRAPHY_LABELS.fetch(geography, geography.capitalize)
  end

  TAINT_SEVERITY_DESCRIPTIONS = {
    1 => 'Trivial irritant',
    2 => 'Surmountable irritant',
    3 => 'Minor irritant',
    4 => 'Major irritant',
    5 => 'Serious irritant',
    6 => 'Hazardous irritant',
    7 => 'Long term lethal',
    8 => 'Inevitably lethal',
    9 => 'Rapidly lethal'
  }.freeze

  def taint_severity_description(code)
    return if code.blank?

    TAINT_SEVERITY_DESCRIPTIONS[code]
  end

  # What a taint of each severity does to those who breathe it, and what protects them.
  TAINT_SEVERITY_EFFECTS = {
    1 => 'inconsequential after 1D weeks of acclimatisation',
    2 => 'inconsequential after 1D months of acclimatisation',
    3 => 'surmountable on a Difficult (10+) END check',
    4 => 'filter masks or TL10+ medical intervention required',
    5 => 'filter masks or TL12+ medical intervention required',
    6 => 'filter masks or TL14+ medical intervention required',
    7 => 'DM-2 to ageing rolls; filter masks required',
    8 => 'death within 1D days; filter masks required, protective clothing recommended',
    9 => 'death within 1D minutes; filter masks and protective clothing required'
  }.freeze

  def taint_severity_effect(code)
    return if code.blank?

    TAINT_SEVERITY_EFFECTS[code]
  end

  TAINT_PERSISTENCE_DESCRIPTIONS = {
    2 => 'Occasional and brief: Occurs periodically or on a 2D roll of 12 per day and lasts 1D hours',
    3 => 'Occasional and lingering: Occurs periodically or on a 2D roll of 12 per day and lasts 1D days',
    4 => 'Irregular: Occurs on a 2D roll of 9+ and lasts for D3 days',
    5 => 'Fluctuating: roll 2D daily: on 6-, reduce severity by one level; on 12 increase severity by one level',
    6 => 'Varying: Always present but roll 2D daily: on 6-, reduce severity by one level for 1D hours',
    7 => 'Varying: Always present but roll 2D daily: on 4-, reduce severity by one level for 1D hours',
    8 => 'Varying: Always present but roll 2D daily: on 2, reduce severity by one level for 1D hours',
    9 => 'Constant: Ever-present at indicated severity'
  }.freeze

  def taint_persistence_description(code)
    return if code.blank?

    TAINT_PERSISTENCE_DESCRIPTIONS[code]
  end

  LAW_UNIFORMITY_DESCRIPTIONS = { 'P' => 'Personal', 'T' => 'Territorial', 'U' => 'Universal' }.freeze
  LAW_JUDICIAL_SYSTEM_DESCRIPTIONS = { 'I' => 'Inquisitorial', 'A' => 'Adversarial', 'T' => 'Traditional' }.freeze

  GOVERNMENT_AUTHORITY_DESCRIPTIONS = {
    'L' => 'Legislative', 'E' => 'Executive', 'J' => 'Judicial', 'B' => 'Balance'
  }.freeze
  GOVERNMENT_CENTRALISATION_DESCRIPTIONS = {
    'C' => 'Confederal', 'F' => 'Federal', 'U' => 'Unitary'
  }.freeze
  GOVERNMENT_STRUCTURE_DESCRIPTIONS = {
    'D' => 'Demos', 'S' => 'Single Council', 'M' => 'Multiple Councils', 'R' => 'Ruler'
  }.freeze

  NO_POPULATION_GOVERNMENT_MESSAGE = 'No government (population 0).'
  NO_POPULATION_LAW_LEVEL_MESSAGE = 'No law level (population 0).'
  NO_POPULATION_TECH_LEVEL_MESSAGE = 'No tech level (population 0).'

  CULTURE_TRAIT_DATA = HasUwp::CULTURE_TRAIT_DATA

  def culture_trait_dm(value) = CultureTraitDm.display(value)

  def transit_matrix_for(star_system)
    bodies = []

    star_system.stars.includes(:orbiting).each do |star|
      bodies << { body: star, au: au_from_primary_for(star), position: absolute_orbit_position_for(star) }
    end

    star_system.stellar_objects.includes(:orbiting).each do |obj|
      next if obj.is_a?(Planetoid)
      next if obj.is_a?(Moon)
      next if obj.is_a?(Ring)
      bodies << { body: obj, au: au_from_primary_for(obj), position: absolute_orbit_position_for(obj) }
    end

    bodies.sort_by { |b| b[:au] }
  end

  def transit_bodies_for(stellar_object)
    return [] unless stellar_object.star_system

    system = stellar_object.star_system
    current_pos = absolute_orbit_position_for(stellar_object)

    bodies = []

    system.stars.includes(:orbiting).each do |star|
      star_pos = absolute_orbit_position_for(star)
      star_au = au_from_primary_for(star)
      distance_km = euclidean_distance_km(current_pos, star_pos)
      bodies << { body: star, au: star_au, distance_km: distance_km }
    end

    system.stellar_objects.includes(:orbiting).each do |obj|
      next if obj.id == stellar_object.id
      next if obj.is_a?(Planetoid)
      next if obj.is_a?(Moon)
      next if obj.is_a?(Ring)
      obj_pos = absolute_orbit_position_for(obj)
      obj_au = au_from_primary_for(obj)
      distance_km = euclidean_distance_km(current_pos, obj_pos)
      bodies << { body: obj, au: obj_au, distance_km: distance_km }
    end

    bodies.sort_by { |b| b[:au] }
  end

  private

  def absolute_orbit_position_for(obj)
    return [0.0, 0.0] if obj.is_a?(Star) && obj.orbiting.nil?

    if obj.orbit_x.present? && obj.orbit_y.present?
      [obj.orbit_x.to_f, obj.orbit_y.to_f]
    else
      [au_from_primary_for(obj) * StellarConstants::AU_TO_KM, 0.0]
    end
  end

  def euclidean_distance_km(pos_a, pos_b)
    Math.sqrt((pos_a[0] - pos_b[0])**2 + (pos_a[1] - pos_b[1])**2)
  end

  def au_from_primary_for(obj)
    if obj.is_a?(Star)
      obj.distance_from_primary_km / StellarConstants::AU_TO_KM
    elsif obj.orbiting.is_a?(Star)
      obj.au.to_f + obj.orbiting.distance_from_primary_km / StellarConstants::AU_TO_KM
    else
      obj.orbiting.present? ? au_from_primary_for(obj.orbiting) : obj.au.to_f
    end
  end

  ORBIT_STRIP_FALLBACK_ICONS = {
    'Star' => 'fa-solid fa-star',
    'PlanetoidBelt' => 'fa-regular fa-ellipsis'
  }.freeze

  # Nodes left to right: the primary (and, for a star, the star it orbits), the object itself and its siblings.
  def orbit_strip_nodes(body)
    if body.is_a?(Star)
      [body.orbiting.presence, body, *body.orbiting_bodies].compact
    elsif body.orbiting.is_a?(Star)
      [body.orbiting, *body.orbit_siblings]
    else
      []
    end
  end

  def orbit_strip_icon(body)
    image = OrbitStripImage.for(body)
    return image_tag(image, alt: '', class: 'orbit-strip-image') if image

    tag.i(class: ORBIT_STRIP_FALLBACK_ICONS.fetch(body.type, 'fa-regular fa-circle-dot'))
  end

  def orbit_strip_path(body)
    body.is_a?(Star) ? star_path(body) : stellar_object_path(body)
  end

  def orbit_strip_label(body)
    body.is_a?(Star) ? body.spectral_classification : body.short_label
  end

  def orbit_strip_title(body)
    kind = body.is_a?(Star) ? body.spectral_classification : body.type_title
    [body.display_name, body.orbit_sequence.presence, kind].compact.uniq.join(' · ')
  end
end
