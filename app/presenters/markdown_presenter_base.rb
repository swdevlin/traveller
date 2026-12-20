class MarkdownPresenterBase
  include ActionView::Helpers::NumberHelper
  include JumpShadowMath
  include FactionsHelper

  ATMOSPHERE_DESCRIPTIONS = StellarObjectsHelper::ATMOSPHERE_DESCRIPTIONS
  ATMOSPHERE_SURVIVAL_REQUIREMENTS = StellarObjectsHelper::ATMOSPHERE_SURVIVAL_REQUIREMENTS
  HYDROGRAPHICS_DESCRIPTIONS = StellarObjectsHelper::HYDROGRAPHICS_DESCRIPTIONS
  HYDROGRAPHICS_DISTRIBUTION_DESCRIPTIONS = StellarObjectsHelper::HYDROGRAPHICS_DISTRIBUTION_DESCRIPTIONS
  TAINT_DESCRIPTIONS = StellarObjectsHelper::TAINT_DESCRIPTIONS
  TAINT_SEVERITY_DESCRIPTIONS = StellarObjectsHelper::TAINT_SEVERITY_DESCRIPTIONS
  TAINT_PERSISTENCE_DESCRIPTIONS = StellarObjectsHelper::TAINT_PERSISTENCE_DESCRIPTIONS
  HABITABILITY_RATING_DESCRIPTIONS = StellarObjectsHelper::HABITABILITY_RATING_DESCRIPTIONS
  RESOURCE_RATING_DESCRIPTIONS = StellarObjectsHelper::RESOURCE_RATING_DESCRIPTIONS
  BIOCOMPLEXITY_DESCRIPTIONS = StellarObjectsHelper::BIOCOMPLEXITY_DESCRIPTIONS
  POPULATION_RANGES = StellarObjectsHelper::POPULATION_RANGES
  CONCENTRATION_RATING_DESCRIPTIONS = StellarObjectsHelper::CONCENTRATION_RATING_DESCRIPTIONS
  LAW_UNIFORMITY_DESCRIPTIONS = StellarObjectsHelper::LAW_UNIFORMITY_DESCRIPTIONS
  LAW_JUDICIAL_SYSTEM_DESCRIPTIONS = StellarObjectsHelper::LAW_JUDICIAL_SYSTEM_DESCRIPTIONS
  GOVERNMENT_AUTHORITY_DESCRIPTIONS = StellarObjectsHelper::GOVERNMENT_AUTHORITY_DESCRIPTIONS
  GOVERNMENT_CENTRALISATION_DESCRIPTIONS = StellarObjectsHelper::GOVERNMENT_CENTRALISATION_DESCRIPTIONS
  GOVERNMENT_STRUCTURE_DESCRIPTIONS = StellarObjectsHelper::GOVERNMENT_STRUCTURE_DESCRIPTIONS
  NO_POPULATION_GOVERNMENT_MESSAGE = StellarObjectsHelper::NO_POPULATION_GOVERNMENT_MESSAGE
  NO_POPULATION_LAW_LEVEL_MESSAGE = StellarObjectsHelper::NO_POPULATION_LAW_LEVEL_MESSAGE
  NO_POPULATION_TECH_LEVEL_MESSAGE = StellarObjectsHelper::NO_POPULATION_TECH_LEVEL_MESSAGE

  def initialize(obj, campaign = nil)
    @obj = obj
    @campaign = campaign
  end

  def render
    lines = []
    lines << "# #{@obj.display_name} (#{@obj.class.model_name.human})"
    lines << ''
    lines.concat(header_fields)
    lines << ''
    lines.concat(summary_section)
    lines.concat(location_section)
    lines.concat(type_sections)
    lines.concat(notes_section)
    lines.join("\n")
  end

  private

  def type_sections
    []
  end

  def summary_section
    []
  end

  def header_fields
    fields = []
    fields << "**UWP:** `#{@obj.uwp}`" if @obj.respond_to?(:uwp) && @obj.uwp.present?
    if (allegiance = @obj.allegiance)
      fields << "**Allegiance:** #{allegiance.name} (#{allegiance.code})"
    end
    if (ref = @obj.effective_reference_url(@campaign)).present?
      fields << "**Library Data:** #{ref}"
    end
    fields
  end

  def location_section
    parent = @obj.orbiting
    star_system = StarSystem.find_by(id: @obj.star_system_id)
    parsec = @obj.parsec || star_system&.parsec

    lines = ['## Location', '']
    lines << "**Orbiting:** #{parent.display_name}" if parent
    lines << "**Star System:** #{star_system.display_name}" if star_system
    lines.concat(subsector_sector_lines(parsec))
    lines << ''
    lines
  end

  def subsector_sector_lines(parsec)
    subsector = parsec&.subsector
    sector = parsec&.sector

    lines = []
    lines << "**Subsector:** #{subsector.name}" if subsector
    if sector
      hex = parsec&.hex_code
      lines << "**Sector:** #{sector.name}#{hex ? " · #{hex}" : ''}"
    end
    lines
  end

  def orbital_data_section
    return [] unless @obj.respond_to?(:orbit) && @obj.orbit.present?

    star_system = StarSystem.find_by(id: @obj.star_system_id)
    parsec = @obj.parsec || star_system&.parsec

    rows = []
    rows << ['Hex', parsec.hex_code] if parsec
    if (allegiance = @obj.allegiance)
      rows << ['Allegiance', "#{allegiance.name} (#{allegiance.code})"]
    end
    rows << ['Orbit', fmt(@obj.orbit, 2)]
    rows << ['AU', "#{fmt(@obj.au, 2)} AU"] if @obj.respond_to?(:au) && @obj.au.present?
    rows << ['Period', format_period(@obj.period)] if @obj.respond_to?(:period) && @obj.period.present?
    rows << ['HZCO Deviation', fmt(@obj.effective_hzco_deviation, 2)] if @obj.respond_to?(:effective_hzco_deviation)
    rows << ['Retrograde', @obj.retrograde ? 'Yes' : 'No'] if @obj.respond_to?(:retrograde)
    rows << ['Inclination', "#{fmt(@obj.inclination, 2)}°"] if @obj.respond_to?(:inclination)
    rows << ['Eccentricity', fmt(@obj.eccentricity, 2)] if @obj.respond_to?(:eccentricity)
    rows.concat(periapsis_apoapsis_rows)
    if @obj.respond_to?(:tidal_lock_target) && @obj.tidal_lock_target
      rows << ['Tidal Effect', @obj.tidal_effect_description]
    end
    if @obj.respond_to?(:sidereal_day) && @obj.sidereal_day.present?
      rows << ['Sidereal Day', "#{fmt(@obj.sidereal_day, 2)} hours"]
    end
    rows << ['Twilight Zone', 'Yes'] if @obj.respond_to?(:twilight_zone) && @obj.twilight_zone
    if @obj.respond_to?(:planetoid_belt_id) && @obj.planetoid_belt_id.present?
      belt = PlanetoidBelt.find_by(id: @obj.planetoid_belt_id)
      rows << ['Belt', belt.display_name] if belt
    end
    table_section('Orbital Data', rows)
  end

  def periapsis_apoapsis_rows
    rows = []
    rows << ['Periapsis', "#{fmt(@obj.periapsis, 2)} au"] if @obj.respond_to?(:periapsis)
    rows << ['Apoapsis', "#{fmt(@obj.apoapsis, 2)} au"] if @obj.respond_to?(:apoapsis)
    rows
  end

  def jump_shadow_section
    distance = @obj.effective_jump_shadow_km
    return [] if distance.nil? || distance <= 0

    lines = ['## Jump Shadow', '']
    lines << "**Distance to Clear:** #{number_with_delimiter(distance.round)} km"
    source = @obj.effective_jump_shadow_source
    lines << "**Shadow Source:** #{source.display_name}" if source
    lines << ''

    times = jump_shadow_travel_times(distance)
    lines << "| #{times.keys.map { |g| "#{g}G" }.join(' | ')} |"
    lines << "| #{Array.new(times.size, '---').join(' | ')} |"
    lines << "| #{times.values.join(' | ')} |"
    lines << ''

    lines
  end

  def starport_section
    code = @obj.respond_to?(:starport_code) ? (@obj.starport_code.presence || 'X') : 'X'
    starport = StellarObjectsHelper::STARPORT_DATA[code] || StellarObjectsHelper::STARPORT_DATA['X']
    rows = [
      ['Starport', "#{code} — #{starport[:quality]}"],
      ['Fuel', starport[:fuel]],
      ['Facilities', starport[:facilities]],
      ['Berthing Cost', format_credits(@obj.respond_to?(:berthing_cost) ? @obj.berthing_cost : nil)],
      ['Refined Fuel Cost', format_credits(@obj.respond_to?(:refined_fuel_cost) ? @obj.refined_fuel_cost : nil)],
      ['Unrefined Fuel Cost', format_credits(@obj.respond_to?(:unrefined_fuel_cost) ? @obj.unrefined_fuel_cost : nil)]
    ]
    table_section('Starport', rows + starport_capacity_rows)
  end

  def economics_section
    rows = []
    rows << ['World Trade Number', @obj.world_trade_number] if @obj.respond_to?(:world_trade_number) && @obj.world_trade_number.present?
    rows << ['Importance', format_importance(@obj.importance)] if @obj.respond_to?(:importance) && @obj.importance.present?
    rows << ['Development Score', fmt(@obj.development_score, 1)] if @obj.respond_to?(:development_score) && @obj.development_score.present?
    rows << ['Per Capita GWP', format_gwp(@obj.per_capita_gwp)] if @obj.respond_to?(:per_capita_gwp) && @obj.per_capita_gwp.present?
    rows << ['Total GWP', format_gwp(@obj.total_gwp)] if @obj.respond_to?(:total_gwp) && @obj.total_gwp.present?
    rows << ['Infrastructure', @obj.infrastructure] if @obj.respond_to?(:infrastructure) && @obj.infrastructure.present?
    rows << ['Resource Units', @obj.resource_units] if @obj.respond_to?(:resource_units) && @obj.resource_units.present?
    rows << ['Resource Factor', @obj.resource_factor] if @obj.respond_to?(:resource_factor) && @obj.resource_factor.present?
    rows << ['Labour Factor', @obj.labour_factor] if @obj.respond_to?(:labour_factor) && @obj.labour_factor.present?
    rows << ['Efficiency', @obj.efficiency] if @obj.respond_to?(:efficiency) && @obj.efficiency.present?
    rows << ['Inequality Rating', @obj.inequality_rating] if @obj.respond_to?(:inequality_rating) && @obj.inequality_rating.present?
    if @obj.respond_to?(:tariff_rate) && @obj.tariff_rate.present?
      rows << ['Tariff Regime', @obj.tariff_regime.humanize] if @obj.respond_to?(:tariff_regime) && @obj.tariff_regime.present?
      rows << ['Tariff Rate', number_to_percentage(@obj.tariff_rate, precision: 0)]
    end
    table_section('Economics', rows)
  end

  def starport_capacity_rows
    return [] unless @obj.respond_to?(:starport_capacity?) && @obj.starport_capacity?

    tons = ->(value) { "#{number_with_delimiter(value)} tons" }
    rows = [['Highport', @obj.has_highport? ? 'Present' : 'None']]
    rows << ['Highport Capacity', tons.call(@obj.highport_capacity)] unless @obj.highport_capacity.nil?
    rows << ['Downport Capacity', tons.call(@obj.downport_capacity)] unless @obj.downport_capacity.nil?
    rows << ['Internal Bay Capacity', tons.call(@obj.internal_bay_capacity)] unless @obj.internal_bay_capacity.nil?
    if @obj.shipyard_capability.present?
      rows << ['Shipyard', StellarObjectsHelper::SHIPYARD_CAPABILITIES.fetch(@obj.shipyard_capability, @obj.shipyard_capability)]
    end
    rows << ['Shipyard Build Capacity', tons.call(@obj.shipyard_build_capacity)] unless @obj.shipyard_build_capacity.nil?
    unless @obj.annual_shipyard_output.nil?
      rows << ['Annual Shipyard Output', "#{number_with_delimiter(@obj.annual_shipyard_output)} tons / year"]
    end
    rows
  end

  def notes_section
    records_section('Survey Records', @obj.player_notes) +
      (Current.owns_campaign? ? records_section('Classified Records', @obj.referee_notes) : [])
  end

  def records_section(title, text)
    return [] if text.blank?

    ["## #{title}", '', text.strip, '']
  end

  def table_section(title, rows)
    return [] if rows.empty?

    lines = ["## #{title}", '', '| Field | Value |', '|---|---|']
    rows.each { |label, value| lines << "| #{label} | #{value} |" }
    lines << ''
    lines
  end

  def message_section(title, message)
    ["## #{title}", '', message, '']
  end

  def physical_data_section
    rows = [
      ['Diameter', "#{@obj.size_code} — #{number_with_delimiter(@obj.diameter&.round)} km"],
      ['Mass', "#{fmt(@obj.mass, 2)} ☉"],
      ['Gravity', "#{fmt(@obj.gravity, 2)} g"],
      ['Density', "#{fmt(@obj.density, 2)} ☉"]
    ]
    table_section('Physical Data', rows)
  end

  def environmental_data_section
    rows = temperature_rows
    rows << ['Rotation (sidereal)', "#{fmt(@obj.rotation, 2)} hours"] if @obj.respond_to?(:rotation) && @obj.rotation.present?
    rows << ['Solar Day', @obj.solar_day_description] if @obj.respond_to?(:solar_day_description) && @obj.solar_day_description
    rows << ['Axial Tilt', "#{fmt(@obj.axial_tilt, 2)}°"] if @obj.respond_to?(:axial_tilt) && @obj.axial_tilt.present?
    rows << ['Albedo', fmt(@obj.albedo, 2)] if @obj.respond_to?(:albedo) && @obj.albedo.present?
    rows << ['Greenhouse', fmt(@obj.greenhouse, 2)] if @obj.respond_to?(:greenhouse) && @obj.greenhouse.present?
    table_section('Environmental Data', rows)
  end

  def temperature_rows
    rows = []
    if @obj.respond_to?(:current_temperature) && @obj.current_temperature.present?
      rows << ['Current Temperature', "#{kelvin_to_celsius(@obj.current_temperature)}°C"]
    end
    rows << ['Temperature', "#{kelvin_to_celsius(@obj.temperature)}°C"] if @obj.temperature.present?
    if @obj.respond_to?(:periapsis_temperature) && @obj.periapsis_temperature.present?
      rows << ['Periapsis Temperature', "#{kelvin_to_celsius(@obj.periapsis_temperature)}°C"]
    end
    if @obj.respond_to?(:apoapsis_temperature) && @obj.apoapsis_temperature.present?
      rows << ['Apoapsis Temperature', "#{kelvin_to_celsius(@obj.apoapsis_temperature)}°C"]
    end
    rows
  end

  def kelvin_to_celsius(kelvin)
    (kelvin - StellarConstants::KELVIN_TO_CELSIUS_OFFSET).round
  end

  def atmosphere_section
    atm = @obj.atmosphere
    return [] if atm.blank?

    rows = [['Atmosphere', "#{atm.code} — #{ATMOSPHERE_DESCRIPTIONS[atm.code]}"]]
    if atm.taint_code.present?
      rows << ['Irritant', "#{atm.taint_code} — #{TAINT_DESCRIPTIONS[atm.taint_code]}"]
      rows << ['Severity', "#{atm.taint_severity} — #{TAINT_SEVERITY_DESCRIPTIONS[atm.taint_severity]}"]
      rows << ['Persistence', "#{atm.taint_persistence} — #{TAINT_PERSISTENCE_DESCRIPTIONS[atm.taint_persistence]}"]
    end
    rows << ['Composition', atm.composition] if atm.composition.present?
    table_section('Atmosphere', rows)
  end

  def hydrographics_section
    hyd = @obj.hydrographics
    return [] if hyd.blank?

    coverage = HYDROGRAPHICS_DESCRIPTIONS[hyd.code]
    coverage = "#{hyd.percentage.round(1).to_s.delete_suffix('.0')}%" if hyd.percentage.present?
    rows = [['Hydrographics', "#{hyd.code} — #{coverage}"]]
    rows << ['Liquid', hyd.liquid_label] if hyd.wet? && hyd.liquid.present?
    rows << ['Geography', StellarObjectsHelper::HYDROGRAPHICS_GEOGRAPHY_LABELS.fetch(hyd.geography, hyd.geography.capitalize)] if hyd.geography.present?
    if hyd.distribution
      rows << ['Distribution', "#{hyd.distribution_roll} — #{hyd.distribution_description}"]
      rows << ['Distribution Effect', hyd.distribution_effect] if hyd.distribution_effect.present?
    end
    rows.concat(ice_cap_rows)
    table_section('Hydrographics', rows)
  end

  def ice_cap_rows
    ice_caps = @obj.respond_to?(:ice_caps) ? @obj.ice_caps : nil
    return [] if ice_caps.blank?

    rows = []
    rows << ['Ice Cap Liquid', ice_caps['liquid']] if ice_caps['liquid'].present?
    rows << ['Ice Cap Melting Point', "#{kelvin_to_celsius(ice_caps['melting_point_k'])}°C"] if ice_caps['melting_point_k']
    rows << ['Ice Cap Edge Temperature', "#{kelvin_to_celsius(ice_caps['edge_temperature_k'])}°C"] if ice_caps['edge_temperature_k']
    rows << ['Ice Cap Edge Latitude', "#{ice_caps['edge_latitude']}°"] unless ice_caps['edge_latitude'].nil?
    rows << ['Ice Cap Coverage', "#{fmt(ice_caps['coverage'].to_f * 100, 1)}%"] unless ice_caps['coverage'].nil?
    rows << ['Ice Cap Note', ice_caps['note']] if ice_caps['note'].present?
    rows
  end

  def population_section
    rows = []
    pop_code = @obj.population_code
    census_population = @obj.census_population
    rows << ['Population', "#{pop_code} — #{population_display(pop_code, census_population)}"] if pop_code.present?
    if @obj.population_concentration_rating.present?
      cr = @obj.population_concentration_rating.to_i
      rows << ['Concentration', "#{cr} — #{CONCENTRATION_RATING_DESCRIPTIONS[cr]}"]
    end
    rows << ['Urbanisation', "#{@obj.population_urbanization_percentage}%"] if @obj.population_urbanization_percentage.present?
    rows << ['Urban Population', number_with_delimiter(@obj.total_urban_population)] if @obj.total_urban_population.present?
    has_city_list = @obj.respond_to?(:cities) && @obj.cities.any?
    rows << ['Major Cities', @obj.population_major_cities] if @obj.population_major_cities.present? && !has_city_list
    if @obj.population_major_city_population.present?
      rows << ['Major City Population', number_with_delimiter(@obj.population_major_city_population)]
    end
    if has_city_list
      @obj.cities.order(population: :desc).each_with_index do |city, i|
        label = city.name.presence || "City #{i + 1}"
        badges = [city.city_type, city.capital_designation].compact
        label = "#{label} (#{badges.join(', ')})" if badges.any?
        rows << [label, number_with_delimiter(city.population)]
      end
    end
    rows << ['Native Sophont', @obj.native_sophont ? (@obj.sophont&.name || 'Yes') : 'No']
    rows << ['Extinct Sophont', @obj.extinct_sophont ? (@obj.extinct_sophont_record&.name || 'Yes') : 'No']
    StellarObjectsHelper::CULTURE_TRAIT_DATA.each do |trait|
      val = @obj.send(trait[:getter])
      next unless val.present?

      rows << [trait[:label], "#{val} (DM #{culture_trait_dm(val)})"]
    end
    if @obj.habitability_rating.present?
      r = @obj.habitability_rating
      rows << ['Habitability Rating', "#{r} — #{HABITABILITY_RATING_DESCRIPTIONS[r]}"]
    end
    rows << ['Biomass Rating', @obj.biomass_rating] if @obj.biomass_rating.present?
    if @obj.biodiversity_rating.present?
      r = @obj.biodiversity_rating
      rows << ['Biodiversity Rating', "#{r} — #{biodiversity_description(r)}"]
    end
    if @obj.biocomplexity_rating.present?
      r = @obj.biocomplexity_rating
      rows << ['Biocomplexity Rating', "#{r} — #{BIOCOMPLEXITY_DESCRIPTIONS[r]}"]
    end
    if @obj.resource_rating.present?
      r = @obj.resource_rating
      rows << ['Resource Rating', "#{r} — #{RESOURCE_RATING_DESCRIPTIONS[r]}"]
    end
    table_section('Population', rows)
  end

  def government_section
    return message_section('Government', NO_POPULATION_GOVERNMENT_MESSAGE) if @obj.no_government?

    governance = @obj.government
    return [] unless governance

    gov = Government.find_by(code: governance.code)
    return [] unless gov

    rows = [['Government', "#{HexDigit.hex_digit(governance.code)} — #{gov.government_type}"]]
    rows << ['Description', gov.description] if gov.description.present?
    [
      [:government_judicial,    'Judicial Structure'],
      [:government_executive,   'Executive Structure'],
      [:government_legislative, 'Legislative Structure']
    ].each do |attr, label|
      val = @obj.public_send(attr)
      rows << [label, "#{val} — #{GOVERNMENT_STRUCTURE_DESCRIPTIONS[val]}"] if val.present?
    end
    if (auth = @obj.government_authority)
      rows << ['Authority', "#{auth} — #{GOVERNMENT_AUTHORITY_DESCRIPTIONS[auth]}"]
    end
    if (cent = @obj.government_centralisation)
      rows << ['Centralisation', "#{cent} — #{GOVERNMENT_CENTRALISATION_DESCRIPTIONS[cent]}"]
    end
    table_section('Government', rows) + factions_section
  end

  def factions_section
    return [] unless @obj.is_a?(HasUwp) && @obj.balkanised?

    world = BalkanisedWorld.new(@obj)
    return [] unless world.any?

    governments = UwpReferenceTables.current.governments_by_code
    ['## Factions', '', '| Profile | Name | Government | Law | TL | Nations | Population | Starport |', '|---|---|---|---|---|---|---|---|'] +
      world.blocs.map { |faction| faction_row(faction, governments) } + [''] +
      relationship_lines(world) + world.blocs.flat_map { |faction| faction_detail_lines(world, faction) }
  end

  def faction_row(faction, governments)
    cells = [faction.profile, faction.display_name, governments[faction.government_code]&.government_type,
             code_or_dash(faction.law_level_code), code_or_dash(faction.tech_level_code), faction.nations.size,
             "#{number_with_delimiter(faction.population)} (#{population_share_display(faction)})",
             faction.hosts_starport? ? 'Yes' : 'No']
    "| #{cells.join(' | ')} |"
  end

  def relationship_lines(world)
    return [] if world.relationships.empty?

    lines = ['### Relationships', '', '| Profile | Relationship | Description | Notes |', '|---|---|---|---|']
    world.relationships.each do |relationship|
      notes = relationship.notes.to_s.squish
      lines << "| #{relationship.profile} | #{relationship.label} | #{relationship.description} | #{notes} |"
    end
    lines << ''
  end

  # The largest nations only: a world can have hundreds.
  def faction_detail_lines(world, faction)
    nations = world.largest_nations_of(faction)
    notes = faction_notes(faction)
    return [] if nations.empty? && notes.empty?

    lines = ["### #{faction.display_name}", '', *notes]
    return lines if nations.empty?

    lines << "The #{nations.size} largest of #{faction.nations.size} nations:" << '' if faction.nations.size > nations.size
    lines.push('| Nation | Name | Population | TL | Starport |', '|---|---|---|---|---|')
    nations.each do |nation|
      tech_levels = [nation.low_common_tech_level, nation.tech_level_code].compact.uniq.map { |code| HexDigit.hex_digit(code) }
      lines << "| #{nation.designation} | #{nation.name} | #{number_with_delimiter(nation.population)} | " \
               "#{tech_levels.join('–')} | #{nation.starport_host? ? 'Yes' : 'No'} |"
    end
    lines << ''
  end

  def faction_notes(faction)
    notes = [faction.player_notes.presence]
    notes << "Classified: #{faction.referee_notes}" if Current.owns_campaign? && faction.referee_notes.present?
    notes.compact.flat_map { |text| [text.strip, ''] }
  end

  def code_or_dash(code) = code ? HexDigit.hex_digit(code) : '—'

  def law_level_section
    return message_section('Law Level', NO_POPULATION_LAW_LEVEL_MESSAGE) if @obj.no_law_level?
    return [] unless @obj.law_level

    law_by_code = UwpReferenceTables.current.law_levels_by_code
    rows = [['Law Level', HexDigit.hex_digit(@obj.law_level.code)]]
    [
      ['Weapons & Armour', @obj.law_level_weapons_and_armour, :weapons],
      ['Criminal Law',     @obj.law_level_criminal_law,       :criminal_law],
      ['Economic Law',     @obj.law_level_economic_law,       :economic_law],
      ['Private Law',      @obj.law_level_private_law,        :private_law],
      ['Personal Rights',  @obj.law_level_personal_rights,    :personal_law]
    ].each do |label, sub_code, col|
      next unless sub_code

      sub = law_by_code[sub_code]
      rows << [label, "#{HexDigit.hex_digit(sub_code)} — #{sub&.public_send(col)}"]
    end
    if @obj.law_level_uniformity.present?
      rows << ['Law Uniformity', "#{@obj.law_level_uniformity} — #{LAW_UNIFORMITY_DESCRIPTIONS[@obj.law_level_uniformity]}"]
    end
    if @obj.law_level_judicial_system.present?
      rows << ['Judicial System', "#{@obj.law_level_judicial_system} — #{LAW_JUDICIAL_SYSTEM_DESCRIPTIONS[@obj.law_level_judicial_system]}"]
    end
    rows << ['Death Penalty', @obj.law_level_death_penalty ? 'Yes' : 'No']
    rows << ['Presumed Innocence', @obj.law_level_presumed_innocence ? 'Yes' : 'No']
    rows << ['Econometric Infractions Admin.', @obj.law_level_econometric_infractions_administrative ? 'Yes' : 'No']
    table_section('Law Level', rows)
  end

  def tech_level_section
    return message_section('Tech Level', NO_POPULATION_TECH_LEVEL_MESSAGE) if @obj.no_tech_level?
    return [] unless @obj.tech_level_code.present?

    tl = TechLevel.find_by(code: @obj.tech_level_code)
    return [] unless tl

    rows = [['Tech Level', "#{HexDigit.hex_digit(@obj.tech_level_code)} — #{tl.descriptor}"]]
    rows << ['Era', tl.short_description] if tl.short_description.present?

    tl_data = @obj.data&.dig('tech_level')
    if tl_data.present?
      tl_records = TechLevel.where(code: tl_data.values.grep(Integer).uniq).index_by(&:code)
      %i[electronics energy land sea air space personal_military heavy_military manufacturing medical environmental].each do |cap|
        c = tl_data[cap.to_s]
        next unless c
        val = tl_records[c]&.public_send(cap)
        rows << [cap.to_s.humanize, "#{HexDigit.hex_digit(c)} — #{val}"] if val.present?
      end
    else
      %i[electronics energy land sea air space personal_military heavy_military manufacturing medical environmental].each do |cap|
        val = tl.public_send(cap)
        rows << [cap.to_s.humanize, val] if val.present?
      end
    end
    rows << ['Environmental', tl.environmental] if tl.environmental.present?
    table_section('Tech Level', rows)
  end

  def fmt(value, precision)
    return '' if value.nil?

    number_with_precision(value, precision: precision, strip_insignificant_zeros: true)
  end

  def format_period(period)
    return '' if period.nil?

    if period > 730
      "#{number_with_precision(period / 365.25, precision: 1, strip_insignificant_zeros: true)} y"
    else
      "#{number_with_precision(period, precision: 1, strip_insignificant_zeros: true)} d"
    end
  end

  def format_importance(value)
    return nil if value.nil?

    value >= 0 ? "+#{value}" : value.to_s
  end

  def format_gwp(value)
    return nil if value.nil?

    number_to_human(value, units: { thousand: 'K', million: 'M', billion: 'B', trillion: 'Tr' }, precision: 2)
  end

  def format_credits(value)
    return '—' if value.nil?

    number_to_currency(value, unit: 'Cr', precision: 0)
  end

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

  def population_display(code, census_population)
    return number_with_delimiter(census_population) if census_population.present?

    POPULATION_RANGES[code.to_i]
  end

  def culture_trait_dm(value) = CultureTraitDm.display(value)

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
end
