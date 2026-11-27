# frozen_string_literal: true

# Composes the IISS Class IV Part P Survey form (form 0407F-IV PART P, from the World Builder's Handbook), the detailed
# physical survey of a world, as pages of HandoutCanvas primitives for star_systems/handout.svg.erb to draw and
# SvgPdf to turn into a PDF.
#
# It is laid out like the system overview (see SurveyFormLayout) with a section for each part of the Handbook's form:
# orbit, size, atmosphere, hydrographics, rotation, temperature, life, resources and habitability, and a table of the
# world's moons as its subordinates. A section is left out where the world has nothing to put in it. The surface map,
# if one has been generated or uploaded, is on the first page when there is room for it at a reasonable size, and on a
# second page when there is not. Like the other handouts it is for the players, so the port briefing holds the
# world's player notes, never its referee notes. The survey dates are left blank to be written in.
class WorldSurveyForm
  include SurveyFormLayout
  include SurveyFormCells
  include SurveyFormatting
  include JumpShadowMath

  TITLE = 'IISS CLASS IV SURVEY'
  FORM_NUMBER = 'FORM 0407F-IV PART P'

  MOON_COLUMNS = [
    [:object, 'Object', 3.0], [:sah, 'SAH/UWP', 3.0], [:orbit_pd, 'Orbit (PD)', 2.4], [:orbit_km, 'Orbit (km)', 2.6],
    [:eccentricity, 'Ecc', 1.8], [:diameter, 'Diameter (km)', 2.2], [:density, 'Density (⊕)', 2.0],
    [:mass, 'Mass (⊕)', 2.0], [:period, 'Period', 2.4], [:size, 'Size (°)', 2.0]
  ].freeze
  MOON_TEXT_COLUMNS = %i[object sah].freeze
  MOON_ROW_HEIGHT = 5.0
  MIN_ROW_HEIGHT = 2.6
  # The port briefing is never made smaller than this by a long list of moons.
  COMMENTS_MIN_HEIGHT = 20.0

  HOURS_PER_DAY = 24
  NO_TAINTS = 'None'
  COLUMN_GAP = 6.0
  EARTH_DIAMETER_KM = 12_742.0
  # Escape velocity at the surface of a body of one Earth mass and radius, in km/s.
  EARTH_ESCAPE_VELOCITY = 11.186
  FIELD_MAX_CHARACTERS = 24
  UWP_SIZE = 5.0
  CAPTION_SIZE = 2.0
  MAP_GAP = 3.0
  # The map is put on the first page only if it can be at least this share of the page's width there.
  INLINE_MAP_MIN_SHARE = 0.4

  attr_reader :width, :height

  def initialize(world, campaign, theme: nil)
    @world = world
    @system = world.star_system
    @parent = world.orbiting
    @campaign = campaign
    @height, @width = portrait_size(campaign)
    @colours = colours_for(theme)
  end

  # The form's pages: the survey, then the surface map if there is one.
  def pages
    @pages ||= [SurveyFormPage.new(@width, @height, compose)] + map_pages
  end

  def filename
    "#{world_name.parameterize}-class-iv-survey.pdf"
  end

  private

  def title = TITLE
  def form_number = FORM_NUMBER
  def heading_name = world_name
  def comments_text = @world.player_notes

  def world_name
    @world.name.presence || [@system&.display_name, @world.orbit_sequence].compact_blank.join(' ')
  end

  def location_line
    parsec = @world.parsec || @system&.parsec
    [
      @world.orbit_sequence.presence,
      parsec&.sector&.name,
      parsec&.hex_code,
      parsec&.subsector&.name&.then { |name| "#{name} subsector" }
    ].compact_blank.join(' · ')
  end

  def fields
    [['Primary Object(s)', @parent&.display_name.to_s.truncate(FIELD_MAX_CHARACTERS).presence || BLANK],
     ['System Age (Gyr)', age_text], ['Travel Zone', @system&.travel_zone&.name.presence || BLANK]]
  end

  def age_text
    age = @system&.age
    age.blank? ? BLANK : decimal(age, 1)
  end

  def helpers = ApplicationController.helpers

  # ---- page one ------------------------------------------------------------------------------

  def compose
    @items = []
    y = compose_header(MARGIN)
    y = compose_fields(y)
    y = compose_sections(y)
    y = compose_subordinates(y)
    y = compose_inline_map(y)
    compose_comments(y)
    compose_footer
    @items
  end

  # The sections, two side by side to leave the page room for the map. Jump shadow is not a list of cells, so it is
  # drawn by compose_jump_shadow.
  SECTION_PAIRS = [
    [['Orbit', :orbit_cells], ['Jump shadow', :jump_shadow]],
    [['Size', :size_cells], ['Rotation', :rotation_cells]],
    [['Atmosphere', :atmosphere_cells], ['Hydrographics', :hydrographics_cells]],
    [['Temperature', :temperature_cells], ['Life', :life_cells]],
    [['Resources and habitability', :assessment_cells]]
  ].freeze
  private_constant :SECTION_PAIRS

  def section_pairs = SECTION_PAIRS

  # Returns the y below the sections.
  def compose_sections(y)
    section_pairs.reduce(y) { |top, pair| compose_section_pair(top, pair) }
  end

  # Returns the y below the lower of the two. A section on its own has the whole width of the page.
  def compose_section_pair(y, pair)
    return compose_one_section(y, *pair.first) if pair.one?

    column_width = (content_width - COLUMN_GAP) / 2
    pair.each_with_index.map do |(title, source), index|
      within_column(MARGIN + (index * (column_width + COLUMN_GAP)), column_width) do
        compose_one_section(y, title, source)
      end
    end.max
  end

  def compose_one_section(y, title, source)
    source == :jump_shadow ? compose_jump_shadow(y, title) : compose_section(y, title, send(source))
  end

  # The world's UWP, or the like, at the right of the title block, as on the system overview.
  def compose_header(top)
    right = @width - MARGIN
    if (profile = header_profile)
      label, value = profile
      @items << text(right, top + 7.5, label, size: 1.8, fill: :muted, anchor: 'end', spacing: 0.2)
      @items << text(right, top + 13.0, value, size: UWP_SIZE, font: :display, weight: 'bold', anchor: 'end')
    end
    super
  end

  # The label and value shown at the right of the title block, if there is one: the UWP of a world.
  def header_profile
    uwp = @world.uwp.presence
    ['SAH/UWP', uwp] if uwp
  end

  def orbit_cells
    [['Orbit#', decimal(@world.orbit)], ['AU', decimal(@world.au, 3)], ['Eccentricity', decimal(@world.eccentricity)],
     ['Inclination', degrees(@world.inclination)], ['Period', period_text],
     ['HZCO deviation', decimal(@world.effective_hzco_deviation)],
     ['Direction', @world.retrograde ? 'Retrograde' : nil]]
  end

  def period_text
    days = @world.period
    return if days.nil?

    days < DAYS_PER_YEAR || days >= DAYS_PER_YEAR * WHOLE_YEARS_FROM ? period(days) : "#{period(days)} (#{decimal(days, 1)} d)"
  end

  def size_cells
    [['Diameter (km)', ("#{@world.size_code} · #{whole(@world.diameter)}" if @world.diameter), 2],
     ['Density (⊕)', decimal(@world.density)], ['Gravity (g)', decimal(@world.gravity)],
     ['Mass (⊕)', decimal(@world.mass, MASS_PRECISION)], ['Escape v (km/s)', escape_velocity]]
  end

  def escape_velocity
    return unless @world.mass && @world.diameter&.positive?

    decimal(EARTH_ESCAPE_VELOCITY * Math.sqrt(@world.mass / (@world.diameter / EARTH_DIAMETER_KM)))
  end

  def atmosphere_cells
    atmosphere = @world.atmosphere
    code = atmosphere&.code
    return [] if code.nil?

    taints = taint_text(atmosphere)
    [['Atmosphere', "#{HexDigit.hex_digit(code)} — #{helpers.atmosphere_description(code)}", 2],
     ['Pressure (bar)', decimal(atmosphere.bar, 3)], ['O2 (bar)', oxygen_pressure(atmosphere)],
     ['Survival requirement',
      helpers.atmosphere_survival_requirement(code, tainted: atmosphere.taint_code.present?)],
     ['Taints', taints, taints == NO_TAINTS ? 1 : 2], ['Composition', atmosphere.composition, 2]]
  end

  # The partial pressure of the oxygen, from its share of the gas mix.
  def oxygen_pressure(atmosphere)
    share = Array(atmosphere.gases).sum { |gas| gas['gas'] == 'Oxygen' ? gas['percentage'].to_f : 0.0 }
    return unless atmosphere.bar && share.positive?

    decimal(atmosphere.bar * share / 100.0, 3)
  end

  def taint_text(atmosphere)
    return NO_TAINTS if atmosphere.taint_code.blank?

    ["#{atmosphere.taint_code} — #{helpers.taint_description(atmosphere.taint_code)}",
     "severity #{atmosphere.taint_severity}", "persistence #{atmosphere.taint_persistence}"].join(', ')
  end

  def hydrographics_cells
    hydrographics = @world.hydrographics
    return [] if hydrographics&.code.nil?

    distribution = hydrographics.distribution
    [['Hydrographics', "#{HexDigit.hex_digit(hydrographics.code)} — #{helpers.hydrographics_coverage(hydrographics)}", 2],
     ['Liquid', hydrographics.liquid],
     ['Distribution', (distribution && "#{HexDigit.hex_digit(distribution)} — " \
                                       "#{helpers.hydrographics_distribution_description(distribution)}"), 2],
     ['Ice caps', ice_cap_text, 2]]
  end

  def ice_cap_text
    caps = @world.try(:ice_caps)
    return if caps.blank?

    coverage = caps['coverage'] && "#{decimal(caps['coverage'].to_f * 100, 1)}% coverage"
    [caps['liquid'], coverage].compact_blank.join(', ').presence
  end

  def rotation_cells
    [['Sidereal day (h)', decimal(sidereal_hours)], ['Solar day (h)', decimal(solar_day_hours)],
     ['Solar days/year', solar_days_per_year], ['Axial tilt', degrees(@world.axial_tilt)],
     ['Tidal lock', @world.tidal_lock_target&.display_name || 'No'],
     ['Twilight zone', @world.twilight_zone ? 'Yes' : nil]]
  end

  def sidereal_hours = @world.sidereal_day.presence || @world.rotation

  # How long the sun takes to return to the same place in the sky, from the day and the year. A tidally locked world
  # has no solar day.
  def solar_day_hours
    sidereal = sidereal_hours
    year = @world.period.to_f * HOURS_PER_DAY
    return if sidereal.nil? || !sidereal.positive? || !year.positive? || @world.tidal_lock_target

    rate = (1.0 / sidereal) + ((@world.retrograde ? 1 : -1) * (1.0 / year))
    rate.abs < Float::EPSILON ? nil : (1.0 / rate).abs
  end

  def solar_days_per_year
    solar = solar_day_hours
    solar && decimal(@world.period * HOURS_PER_DAY / solar, 2)
  end

  def temperature_cells
    [['Mean', temperature_text(@world.temperature)], ['At periapsis', temperature_text(@world.periapsis_temperature)],
     ['At apoapsis', temperature_text(@world.apoapsis_temperature)],
     ['Current', temperature_text(@world.current_temperature)],
     ['Albedo', decimal(@world.albedo)], ['Greenhouse', decimal(@world.greenhouse)]]
  end

  def temperature_text(kelvin)
    return if kelvin.nil?

    "#{(kelvin - StellarConstants::KELVIN_TO_CELSIUS_OFFSET).round}°C | #{kelvin.round}K"
  end

  def life_cells
    [['Biomass', @world.biomass_rating&.to_s], ['Biocomplexity', @world.biocomplexity_rating&.to_s],
     ['Biodiversity', @world.biodiversity_rating&.to_s], ['Compatibility', @world.compatibility_rating&.to_s],
     ['Native sophont', native_sophont_text], ['Extinct sophont', extinct_sophont_text]]
  end

  def native_sophont_text = @world.native_sophont ? (@world.sophont&.name || 'Extant') : 'None'

  def extinct_sophont_text = @world.extinct_sophont ? (@world.extinct_sophont_record&.name || 'Yes') : nil

  def assessment_cells
    resources = @world.resource_rating
    habitability = @world.habitability_rating
    [['Resources', (resources && "#{resources} — #{helpers.resource_rating_description(resources)}"), 2],
     ['Habitability', (habitability && "#{habitability} — #{helpers.habitability_rating_description(habitability)}"), 2]]
  end

  def degrees(value) = value.nil? ? nil : "#{decimal(value)}°"

  # ---- jump shadow ---------------------------------------------------------------------------

  # The maneuver drive ratings the table gives times for, in G: the same 1G to 6G as the system overview.
  JUMP_SHADOW_RATINGS = (1..6).to_a.freeze
  JUMP_SHADOW_ROW_HEIGHT = 5.0

  # How far the jump shadow reaches, allowing for those of the bodies it orbits, and which of them casts it.
  def jump_shadow_distance = @world.effective_jump_shadow_km
  def jump_shadow_source = @world.effective_jump_shadow_source

  # The distance a ship must be from the world to jump, where it comes from, and how long it takes a ship of each
  # acceleration to cover it, accelerating halfway and decelerating the rest. Nothing if there is no shadow.
  def compose_jump_shadow(y, title)
    distance = jump_shadow_distance
    return y unless distance&.positive?

    top = compose_cells(compose_heading(y, title), [['Distance (km)', whole(distance), 2],
                                                    ['Source', jump_shadow_source&.display_name, 2]]
                                                   .select { |_, value, _| value.present? })
    times = jump_shadow_travel_times(distance, max_g: JUMP_SHADOW_RATINGS.last)
    columns = JUMP_SHADOW_RATINGS.map { |rating| [:"g#{rating}", "#{rating}G", 1.0] }
    row = Struct.new(*columns.map(&:first)).new(*times.values)
    compose_table(top, columns, [row], row_height: JUMP_SHADOW_ROW_HEIGHT, text_columns: columns.map(&:first)) +
      CELLS_SECTION_GAP
  end

  # ---- subordinates --------------------------------------------------------------------------

  def subordinates_title = 'Subordinates'
  def moon_columns = MOON_COLUMNS

  def subordinate_rows = @subordinate_rows ||= SurveySubordinateRows.new(@world)

  def compose_subordinates(y)
    compose_row_table(y, subordinates_title, moon_columns, subordinate_rows.rows, MOON_TEXT_COLUMNS,
                      MOON_ROW_HEIGHT) { |hidden| SurveySubordinateRows::Row.new(object: "+ #{hidden} more") }
  end

  # When the table has room for only some of the moons, the largest are the ones it lists.
  def capped_rows(rows, capacity)
    return rows if rows.size <= capacity

    subordinate_rows.largest(capacity - 1) + [yield(rows.size - (capacity - 1))]
  end

  # A table under a heading, with the rows made shorter, down to a limit, to fit the room below it, and the block
  # given the number of rows that still do not fit to make a last row that says so. Returns the y below it.
  def compose_row_table(y, title, columns, rows, text_columns, row_height, fit_columns: [])
    return y if rows.empty?

    top = title ? compose_heading(y, title) : y
    available = bottom - top - comments_reserve - SECTION_GAP
    rows = capped_rows(rows, (available / MIN_ROW_HEIGHT).floor - 1) { |hidden| yield hidden }

    compose_table(top, columns, rows, row_height: [row_height, available / (rows.size + 1)].min,
                                      text_columns: text_columns, fit_columns: fit_columns) + SECTION_GAP
  end

  # The room the table leaves for the port briefing, so that a long table cannot push it off the page.
  def comments_reserve = comments_text.present? ? COMMENTS_MIN_HEIGHT : 0.0

  # ---- surface map ---------------------------------------------------------------------------

  # The map goes on the survey's own page if there is room for it at a reasonable size, and otherwise on a page of its
  # own after it.
  def map_pages
    return [] if @map_inline || map_image.nil?

    [SurveyFormPage.new(@width, @height, compose_map_page(*map_image))]
  end

  def map_image
    return @map_image if defined?(@map_image)

    @map_image = PlanetMapImage.for(@world)
  end

  def compose_inline_map(y)
    return y unless map_image

    href, aspect = map_image
    top = y + HEADING_HEIGHT
    room = bottom - top - CAPTION_SIZE - MAP_GAP - comments_height - SECTION_GAP
    return y if content_width * INLINE_MAP_MIN_SHARE / aspect > room

    @map_inline = true
    place_map(compose_heading(y, 'Surface map'), href, aspect, room) + SECTION_GAP
  end

  def compose_map_page(href, aspect)
    @items = []
    y = compose_heading(compose_header(MARGIN), 'Surface map')
    place_map(y, href, aspect, bottom - y - CAPTION_SIZE - MAP_GAP)
    compose_footer
    @items
  end

  # The map as large as will fit the page's width and `room` high, centred, with its caption. Returns the y below it.
  def place_map(top, href, aspect, room)
    image_width = [content_width, room * aspect].min
    image_height = image_width / aspect
    @items << HandoutCanvas::Image.new(x: MARGIN + ((content_width - image_width) / 2), y: top, width: image_width,
                                       height: image_height, href: href)
    @items << text(MARGIN, top + image_height + MAP_GAP + CAPTION_SIZE, "#{world_name} · surface map".upcase,
                   size: CAPTION_SIZE, fill: :muted, spacing: 0.2)
    top + image_height + MAP_GAP + CAPTION_SIZE
  end
end
