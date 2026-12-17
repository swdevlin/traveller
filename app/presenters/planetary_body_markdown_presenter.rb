class PlanetaryBodyMarkdownPresenter < MarkdownPresenterBase
  private

  def jump_shadow_section
    distance = @obj.effective_jump_shadow_km
    return [] if distance.nil? || distance <= 0

    lines = ['## Jump Shadow', '']
    lines << "**Distance to Clear:** #{number_with_delimiter(distance.round)} km"
    source = @obj.effective_jump_shadow_source
    lines << "**Shadow Source:** #{source.display_name}" if source
    lines << ''
    lines
  end

  def summary_section
    planetary_profile_summary
  end

  def type_sections
    orbital_data_section +
      jump_shadow_section +
      starport_section +
      physical_data_section +
      environmental_data_section +
      atmosphere_section +
      hydrographics_section +
      population_section +
      economics_section +
      government_section +
      law_level_section +
      tech_level_section
  end

  def planetary_profile_summary
    atmosphere = @obj.atmosphere
    atmosphere_code = atmosphere&.code
    atmosphere_tainted = atmosphere&.tainted?
    population = @obj.population
    population_code = population&.dig('code')
    census_population = population&.dig('censusPopulation')
    government = @obj.government ? Government.find_by(code: @obj.government.code) : nil
    law_level = @obj.law_level ? LawLevel.find_by(code: @obj.law_level.code) : nil
    tl = @obj.tech_level_code.present? ? TechLevel.find_by(code: @obj.tech_level_code) : nil

    rows = []
    rows << ['UWP', @obj.uwp] if @obj.uwp.present?
    if @obj.starport_code.present?
      starport = StellarObjectsHelper::STARPORT_DATA[@obj.starport_code]
      rows << ['Starport', "#{@obj.starport_code} — #{starport[:quality]}; #{starport[:fuel]}; #{starport[:facilities]}"] if starport
      rows << ['Berthing Cost', format_credits(@obj.berthing_cost)]
      rows << ['Refined Fuel Cost', format_credits(@obj.refined_fuel_cost)]
      rows << ['Unrefined Fuel Cost', format_credits(@obj.unrefined_fuel_cost)]
    end
    rows << ['Gravity', "#{fmt(@obj.gravity, 2)} g"] if @obj.gravity.present?
    if @obj.temperature.present?
      celsius = (@obj.temperature - StellarConstants::KELVIN_TO_CELSIUS_OFFSET).round
      rows << ['Temperature', "#{celsius}°C"]
    end
    rows << ['Survival Req.', atmosphere_survival_requirement(atmosphere_code, tainted: atmosphere_tainted)]
    rows << ['Atmosphere', atmosphere.composition] if atmosphere&.composition.present?
    hydrographics = @obj.hydrographics
    rows << ['Hydrographics Liquid', hydrographics.liquid_label] if hydrographics&.wet? && hydrographics.liquid.present?
    rows << ['Population', "#{HexDigit.hex_digit(population_code.to_i)} — #{population_display(population_code, census_population)}"] if population_code.present?
    if @obj.no_government?
      rows << ['Government', '—']
    else
      rows << ['Government', "#{HexDigit.hex_digit(government.code)} — #{government.government_type}"] if government
    end
    if @obj.no_law_level?
      rows << ['Law Level', '—']
    else
      rows << ['Law Level', "#{HexDigit.hex_digit(law_level.code)} — #{law_level.weapons}"] if law_level
    end
    if tl
      tl_value = "#{HexDigit.hex_digit(tl.code)} — #{tl.descriptor}"
      tl_value += "; #{tl.short_description}" if !@obj.no_tech_level? && tl.short_description.present?
      rows << ['Tech Level', @obj.no_tech_level? ? '—' : tl_value]
    elsif @obj.no_tech_level?
      rows << ['Tech Level', '—']
    end
    trade_codes = @obj.trade_codes.sort_by(&:code)
    rows << ['Trade Codes', trade_codes.map { |tc| "#{tc.code} (#{tc.definition})" }.join(', ')] if trade_codes.any?
    rows << ['Native Sophont', @obj.native_sophont ? (@obj.sophont&.name || 'Extant') : 'None']
    rows << ['Extinct Sophont', @obj.extinct_sophont_record&.name || 'Yes'] if @obj.extinct_sophont

    lines = table_section('Planetary Profile', rows)

    distance = @obj.effective_jump_shadow_km
    if distance&.positive?
      times = jump_shadow_travel_times(distance)
      lines << '## Jump Shadow Times'
      lines << ''
      lines << "| #{times.keys.map { |g| "#{g}G" }.join(' | ')} |"
      lines << "| #{Array.new(times.size, '---').join(' | ')} |"
      lines << "| #{times.values.join(' | ')} |"
      lines << ''
    end

    lines
  end
end
