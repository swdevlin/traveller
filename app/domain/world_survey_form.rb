# frozen_string_literal: true

# Composes the IISS Class IV Part P Survey form (form 0407F-IV PART P, from the World Builder's Handbook), the detailed
# physical survey of a world, as pages of HandoutCanvas primitives for star_systems/handout.svg.erb to draw and
# SvgPdf to turn into a PDF.
#
# It is laid out like the system overview (see SurveyFormLayout) with a section for each part of the Handbook's form.
# The title block has just the sector and hex, with no row of fields under it: the system's age and travel zone are
# left to the system form, and the star the world orbits leads the orbit section. The world's starport (if it has
# one), size, orbit, rotation and jump shadow are in a column at the left with a diagram of the orbits of all its moons
# beside it; then come atmosphere, hydrographics, temperature, life, population, government, resources and
# habitability, two side by side (with no moons, the column's sections flow into these in pairs across the page), and
# the moons: their counts on the heading line, over a table of them. A section is left out where the world has nothing
# to put in it. The surface map, if one has been generated or uploaded, is on the first page when there is room for it
# at a reasonable size, beside the port briefing when that lets it be larger than above it. It matters more than the
# moons, so when there is not, the moons go on a second page to make
# room for it; only if that is still not enough does the map go on the second page instead (see layout_pages). Like
# the other handouts it is for the players, so the port briefing holds the
# world's player notes, never its referee notes. The survey dates are left blank to be written in.
class WorldSurveyForm
  include SurveyFormLayout
  include SurveyFormCells
  include SurveyFormatting
  include JumpShadowMath

  TITLE = 'IISS CLASS IV SURVEY'
  FORM_NUMBER = 'FORM 0407F-IV PART P'

  # The orbit is in kilometres only, not also in planetary diameters.
  MOON_COLUMNS = [
    [:object, 'Moon', 3.0], [:sah, 'SAH/UWP', 3.0], [:orbit_km, 'Orbit (km)', 2.6],
    [:eccentricity, 'Ecc', 1.8], [:diameter, 'Diameter (km)', 2.2], [:density, 'Density (⊕)', 2.0],
    [:mass, 'Mass (⊕)', 2.0], [:period, 'Period', 2.4], [:size, 'Size (°)', 2.0]
  ].freeze
  MOON_TEXT_COLUMNS = %i[object sah].freeze
  MOON_ROW_HEIGHT = 5.0
  MIN_ROW_HEIGHT = 2.6
  # The fewest rows a table cut short can have: one entry, and the row that says how many more there are.
  MIN_CAPPED_ROWS = 2
  # Moon names on the diagram, in the map's own pixels: larger than on screen, as the page is read at arm's length.
  MOON_LABEL_PX = 17
  # The moon diagram is at least this tall, in millimetres, even if the sections beside it are short.
  DIAGRAM_MIN_HEIGHT = 40.0
  # The room the diagram leaves for the moons table below it, so that a tall diagram cannot squeeze it out.
  TABLE_MIN_HEIGHT = 30.0
  # The port briefing is never made smaller than this by a long list of moons.
  COMMENTS_MIN_HEIGHT = 20.0

  HOURS_PER_DAY = 24
  NO_TAINTS = 'None'
  # The starport class of a world with no starport.
  NO_STARPORT = 'X'
  COLUMN_GAP = 6.0
  EARTH_DIAMETER_KM = 12_742.0
  FIELD_MAX_CHARACTERS = 24
  UWP_SIZE = 5.0
  # The map is put on the first page only if it can be at least this share of the page's width there.
  INLINE_MAP_MIN_SHARE = 0.4
  # Beside the map, the port briefing's column is never narrower than this, in millimetres.
  BRIEFING_MIN_WIDTH = 60.0
  # The map's column beside the briefing is narrowed by this much at a time until the briefing fits.
  MAP_COLUMN_STEP = 5.0

  attr_reader :width, :height

  def initialize(world, campaign, theme: nil)
    @world = world
    @system = world.star_system
    @parent = world.orbiting
    @campaign = campaign
    @height, @width = portrait_size(campaign)
    @colours = colours_for(theme)
  end

  # The form's pages: the survey, then the moons or the surface map if they do not all fit on it.
  def pages
    @pages ||= layout_pages.map { |items| SurveyFormPage.new(@width, @height, items) }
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

  # Just the sector and hex address.
  def location_line
    parsec = @world.parsec || @system&.parsec
    [parsec&.sector&.name, parsec&.hex_code].compact_blank.join(' · ')
  end

  # No row of fields under the title: the system's age and travel zone are left to the system form, and the star the
  # world orbits is in the orbit section.
  def fields = []

  # The star's name, if it has one, and its class. A long name is shortened, never the class.
  def primary_star_text
    return BLANK unless @parent.is_a?(Star)

    classification = @parent.spectral_classification
    return classification if @parent.name.blank?

    name = @parent.name.truncate([FIELD_MAX_CHARACTERS - classification.length - 3, 1].max)
    "#{name} (#{classification})"
  end

  def helpers = ApplicationController.helpers

  # ---- pages ---------------------------------------------------------------------------------

  # Everything on one page if it fits. The surface map matters more than the moons, so when there is no room for the
  # map the moons (their diagram and their table) go on a page of their own after the survey, to make room for it
  # there. Only if the map still does not fit does it go on a page of its own instead, with the moons on the survey.
  # The moons also go on a page of their own when the sections leave no room for their table on the survey; then a map
  # that still does not fit has a third page. Each page is a list of items.
  def layout_pages
    first = compose
    moons_crowded_out = @table_crowded_out && subordinate_rows.rows.any?
    return [first] if !moons_crowded_out && (map_image.nil? || @map_inline)

    if subordinate_rows.rows.any?
      @moons_apart = true
      first = compose
      return [first, compose_moons_page] if map_image.nil? || @map_inline
      return [first, compose_moons_page, compose_map_page(*map_image)] if moons_crowded_out

      @moons_apart = false
      first = compose
    end
    [first, compose_map_page(*map_image)]
  end

  # ---- page one ------------------------------------------------------------------------------

  def compose
    @items = []
    @table_crowded_out = false
    y = compose_header(MARGIN)
    y = compose_fields(y)
    y = compose_sections(y)
    y = compose_subordinates(y)
    compose_map_and_comments(y)
    compose_footer
    @items
  end

  # The world's own properties, in a column at the left with the diagram of its moons' orbits beside it. Jump shadow is
  # not a list of cells, so it is drawn by compose_jump_shadow.
  COLUMN_SECTIONS = [['Size', :size_cells], ['Orbit', :orbit_cells], ['Rotation', :rotation_cells],
                     ['Jump shadow', :jump_shadow]].freeze
  # The sections below the column, in order, two side by side to leave the page room for the map.
  SECTIONS = [['Atmosphere', :atmosphere_cells], ['Hydrographics', :hydrographics_cells],
              ['Temperature', :temperature_cells], ['Life', :life_cells], ['Population', :population_cells],
              ['Government', :government_cells], ['Resources and habitability', :assessment_cells]].freeze
  # The starport leads the column, as it leads the UWP.
  STARPORT_SECTION = ['Starport', :starport_cells].freeze
  private_constant :COLUMN_SECTIONS, :SECTIONS, :STARPORT_SECTION

  def column_sections = starport_cells.empty? ? COLUMN_SECTIONS : [STARPORT_SECTION, *COLUMN_SECTIONS]

  # The sections with something to show, paired in order, so that they flow up to fill the place of any left out. A
  # section left on its own at the end has the whole width of the page.
  def section_pairs = SECTIONS.select { |section| section_shown?(section) }.each_slice(2).to_a

  # Whether a section has anything to show. The jump shadow has nothing without a shadow.
  def section_shown?((_, source))
    source == :jump_shadow ? jump_shadow_distance&.positive? : send(source).any?
  end

  # The column and the moon diagram beside it, then the rest of the sections. With no moons to draw, the column's
  # sections and the rest flow together in pairs, so that none leaves an empty place beside it. Returns the y below them.
  def compose_sections(y)
    if moon_orbit_image && column_sections.any? && !@moons_apart
      top = compose_column_and_diagram(y)
      section_pairs.reduce(top) { |below, pair| compose_section_pair(below, pair) }
    else
      flowing = (column_sections + section_pairs.flatten(1)).select { |section| section_shown?(section) }
      flowing.each_slice(2).reduce(y) { |below, pair| compose_section_pair(below, pair) }
    end
  end

  # The width of each of two columns side by side.
  def column_width = (content_width - COLUMN_GAP) / 2

  def compose_column_and_diagram(y)
    right_x = MARGIN + column_width + COLUMN_GAP
    left_end = within_column(MARGIN, column_width) do
      column_sections.reduce(y) { |top, (title, source)| compose_one_section(top, title, source) }
    end
    right_end = within_column(right_x, column_width) { compose_moon_diagram(y, left_end - y - HEADING_HEIGHT) }
    [left_end, right_end].max
  end

  # The diagram, centred with no heading, as large as the frame's width and `height` allow, but never so large that it
  # leaves the moons table too little room below it.
  def compose_moon_diagram(y, height)
    href, aspect = moon_orbit_image
    top = y + HEADING_HEIGHT
    room = [bottom - top - comments_reserve - TABLE_MIN_HEIGHT, [height, DIAGRAM_MIN_HEIGHT].max].min
    image_width = [frame_width, room * aspect].min
    image_height = image_width / aspect
    @items << HandoutCanvas::Image.new(x: left + ((frame_width - image_width) / 2), y: top, width: image_width,
                                       height: image_height, href: href)
    caption_x = left + ((frame_width + image_width) / 2)
    @items << text(caption_x, top + image_height + 2.4, 'NOT TO SCALE', size: 1.7, fill: :muted, anchor: 'end')
    top + image_height + HEADING_HEIGHT + SECTION_GAP
  end

  def moon_orbit_image
    return @moon_orbit_image if defined?(@moon_orbit_image)

    # Moon names in the handout's ink, not the theme accent, which would read as red on some themes.
    @moon_orbit_image = MoonOrbitImage.for(@world, significant_only: false, label: false, show_distances: false,
                                                   label_fill: @colours.fetch(:ink), label_size: MOON_LABEL_PX, trim: true)
  end

  # Returns the y below the lower of the two. A section on its own has the whole width of the page, except the jump
  # shadow, which keeps to a column: its table is no clearer wider.
  def compose_section_pair(y, pair)
    return compose_one_section(y, *pair.first) if pair.one? && pair.first.last != :jump_shadow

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

  # The orbit, led by the star it is around.
  def orbit_cells
    [['Star', primary_star_text, 2], ['Orbit#', decimal(@world.orbit)], ['AU', decimal(@world.au, 3)], ['Eccentricity', decimal(@world.eccentricity)],
     ['Inclination', degrees(@world.inclination)], ['Period', period_text],
     ['HZCO deviation', decimal(@world.effective_hzco_deviation)],
     ['Direction', @world.retrograde ? 'Retrograde' : nil]]
  end

  def period_text
    period(@world.period) if @world.period
  end

  def size_cells
    [['Diameter (km)', (whole(@world.diameter) if @world.diameter)],
     ['Density (⊕)', decimal(@world.density)], ['Gravity (g)', decimal(@world.gravity)],
     ['Mass (⊕)', decimal(@world.mass, MASS_PRECISION)]]
  end

  def atmosphere_cells
    atmosphere = @world.atmosphere
    code = atmosphere&.code
    return [] if code.nil?

    taints = taint_text(atmosphere)
    [['Atmosphere', helpers.atmosphere_description(code)],
     ['Pressure (bar)', decimal(atmosphere.bar, 3)], ['O2 (bar)', oxygen_pressure(atmosphere)],
     ['Survival requirement',
      helpers.atmosphere_survival_requirement(code, tainted: atmosphere.taint_code.present?)],
     ['Taints', taints, taints == NO_TAINTS ? 1 : grid_columns], ['Composition', atmosphere.composition, 2]]
  end

  # The partial pressure of the oxygen, from its share of the gas mix.
  def oxygen_pressure(atmosphere)
    share = Array(atmosphere.gases).sum { |gas| gas['gas'] == 'Oxygen' ? gas['percentage'].to_f : 0.0 }
    return unless atmosphere.bar && share.positive?

    decimal(atmosphere.bar * share / 100.0, 3)
  end

  # How a taint of each persistence comes and goes, as a traveller would notice it. The daily rolls that decide it are
  # for the referee, so they are left out.
  TAINT_PERSISTENCE_SUMMARIES = {
    2 => 'Occurs now and then, for hours at a time.',
    3 => 'Occurs now and then, for days at a time.',
    4 => 'Comes and goes, for days at a time.',
    5 => 'Always present, at times milder and at times worse.',
    6 => 'Always present, often milder for a few hours.',
    7 => 'Always present, sometimes milder for a few hours.',
    8 => 'Always present, rarely milder.',
    9 => 'Always present.'
  }.freeze
  # Persistence beyond the last on the table is constant too.
  CONSTANT_PERSISTENCE = 9
  private_constant :TAINT_PERSISTENCE_SUMMARIES, :CONSTANT_PERSISTENCE

  # The kind of taint and how severe it is, with what that means for those who breathe it, then how it comes and goes:
  # all in words rather than codes. It runs to a sentence or two, so it has a row of its own.
  def taint_text(atmosphere)
    return NO_TAINTS if atmosphere.taint_code.blank?

    kind = helpers.taint_description(atmosphere.taint_code) || atmosphere.taint_code
    [[kind, taint_severity_text(atmosphere.taint_severity)].compact.join(' — '),
     taint_persistence_text(atmosphere.taint_persistence)].compact.join(' ')
  end

  # Such as "major irritant: filter masks or TL10+ medical intervention required."
  def taint_severity_text(code)
    severity = helpers.taint_severity_description(code)
    return if severity.nil?

    effect = helpers.taint_severity_effect(code)
    "#{severity.downcase}#{": #{effect}" if effect}."
  end

  def taint_persistence_text(code)
    TAINT_PERSISTENCE_SUMMARIES[code.to_i.clamp(..CONSTANT_PERSISTENCE)] if code
  end

  def hydrographics_cells
    hydrographics = @world.hydrographics
    return [] if hydrographics&.code.nil?

    [['Hydrographics', helpers.hydrographics_coverage(hydrographics)],
     ['Liquid', hydrographics.liquid],
     ['Distribution', helpers.hydrographics_distribution_description(hydrographics.distribution), 2],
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

  # The ratings by what they mean rather than their numbers, the short ones first so that the rows fill.
  def life_cells
    [['Biomass', helpers.biomass_description(@world.biomass_rating)],
     ['Compatibility', helpers.compatibility_description(@world.compatibility_rating)],
     ['Biocomplexity', helpers.biocomplexity_description(@world.biocomplexity_rating), 2],
     ['Biodiversity', helpers.biodiversity_description(@world.biodiversity_rating), 2],
     ['Native sophont', native_sophont_text], ['Extinct sophont', extinct_sophont_text]]
  end

  def native_sophont_text = @world.native_sophont ? (@world.sophont&.name || 'Extant') : 'None'

  def extinct_sophont_text = @world.extinct_sophont ? (@world.extinct_sophont_record&.name || 'Yes') : nil

  # The census figure where there is one, otherwise the range the population code stands for. Nothing for an
  # uninhabited world.
  def population_cells
    return [] if @world.no_population?

    major_cities = @world.population_major_city_population
    [['Population', helpers.population_display(@world.population_code, @world.census_population), 2],
     ['Major city population', (major_cities && whole(major_cities)), 2]]
  end

  # The kind of government by name rather than code, and what it means. Its breakdown (authority, centralisation and
  # structure) is for the referee, so it is left out. Nothing for a world without one.
  def government_cells
    return [] if @world.no_government?

    code = @world.government_code
    record = code && Government.find_by(code: code)
    [['Government', record&.government_type, 2], ['Description', record&.description, 2]]
  end

  # What the starport offers and what it charges. Its quality is left out: the facilities say as much. Nothing if there
  # is none.
  def starport_cells
    code = @world.starport_code
    starport = StellarObjectsHelper::STARPORT_DATA[code]
    return [] if starport.nil? || code == NO_STARPORT

    [['Facilities', starport[:facilities], 2],
     ['Berthing', credits(@world.berthing_cost)], ['Fuel', fuel_text],
     ['Highport', (@world.has_highport? ? 'Yes' : 'No' if @world.starport_capacity?)],
     ['Shipyard', (helpers.shipyard_capability_label(@world.shipyard_capability) if @world.shipyard_capability.present?)]]
  end

  def credits(value) = value.presence && helpers.format_credits(value)

  # The refined then the unrefined fuel cost. A grade that is not sold is a dash in its place, so the other cannot be
  # taken for it. Nothing if neither is sold.
  def fuel_text
    refined = @world.refined_fuel_cost
    unrefined = @world.unrefined_fuel_cost
    return if refined.blank? && unrefined.blank?

    [helpers.format_credits(refined), helpers.format_credits(unrefined)].join(' / ')
  end

  # The ratings by what they mean rather than their numbers.
  def assessment_cells
    [['Resources', helpers.resource_rating_description(@world.resource_rating), 2],
     ['Habitability', helpers.habitability_rating_description(@world.habitability_rating), 2]]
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

  def subordinate_rows = @subordinate_rows ||= SurveySubordinateRows.new(@world)

  # The moons, unless they are on a page of their own.
  def compose_subordinates(y) = @moons_apart ? y : compose_moons(y)

  # The moons: their counts on the heading line, over the table of them.
  def compose_moons(y)
    compose_counted_table(y, 'Moons', moon_count_cells, MOON_COLUMNS, subordinate_rows.rows, MOON_TEXT_COLUMNS,
                          MOON_ROW_HEIGHT) do |hidden|
      SurveySubordinateRows::Row.new(object: "+ #{hidden} more")
    end
  end

  # A table under a heading with the counts of what is in it on the heading line, at the right. Nothing if there are
  # no rows. Returns the y below it.
  def compose_counted_table(y, title, count_cells, columns, rows, text_columns, row_height, &more)
    return y if rows.empty?
    return crowd_out_table(y) unless room_for_rows?(y + HEADING_HEIGHT, rows)

    top = compose_heading(y, title)
    @items << text(left + frame_width, y + 2.4, count_line(count_cells), size: 1.9, fill: :muted, anchor: 'end',
                                                                          spacing: 0.15)
    compose_row_table(top, nil, columns, rows, text_columns, row_height, &more)
  end

  # The counts on one line.
  def count_line(cells)
    cells.select { |_, value| value.present? }.map { |label, value| "#{label.upcase}: #{value}" }.join('  ·  ')
  end

  # How many moons there are in all, of size 1 or larger, and of size S, and of size 0 if there are any, and rings.
  def moon_count_cells
    cells = size_count_cells('Total moons', subordinate_rows.moons.size, subordinate_rows.size_counts)
    cells << ['Rings', @world.rings.count.to_s] if @world.rings.exists?
    cells
  end

  # The sizes below 1, which are counted separately from the larger ones.
  SMALLER_SIZES = %w[0 S].freeze
  private_constant :SMALLER_SIZES

  # The total, then how many are of size 1 or larger and of size S, and of size 0 if there are any, from counts by size.
  def size_count_cells(total_label, total, counts)
    larger = counts.reject { |size, _| SMALLER_SIZES.include?(size) }.values.sum
    cells = [[total_label, total.to_s], ['Size 1+', larger.to_s], ['Size S', counts.fetch('S', 0).to_s]]
    cells << ['Size 0', counts['0'].to_s] if counts['0']
    cells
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

    return crowd_out_table(y) unless room_for_rows?(title ? y + HEADING_HEIGHT : y, rows)

    top = title ? compose_heading(y, title) : y
    available = bottom - top - comments_reserve - SECTION_GAP
    rows = capped_rows(rows, row_capacity(top)) { |hidden| yield hidden }

    compose_table(top, columns, rows, row_height: [row_height, available / (rows.size + 1)].min,
                                      text_columns: text_columns, fit_columns: fit_columns) + SECTION_GAP
  end

  # How many rows, after the row of headings, fit below the top at the smallest row height.
  def row_capacity(top) = ((bottom - top - comments_reserve - SECTION_GAP) / MIN_ROW_HEIGHT).floor - 1

  # Whether the rows fit below the top, all of them or cut short to the fewest a table can be cut to.
  def room_for_rows?(top, rows) = rows.size <= row_capacity(top) || row_capacity(top) >= MIN_CAPPED_ROWS

  # A table with no room for it is left out, and noted, so that the moons can be given a page of their own. Returns
  # the y, unchanged.
  def crowd_out_table(y)
    @table_crowded_out = true
    y
  end

  # The room the table leaves for the port briefing, so that a long table cannot push it off the page.
  # None on the moons page, which has no port briefing.
  def comments_reserve = comments_text.present? && !@moons_page ? COMMENTS_MIN_HEIGHT : 0.0

  # ---- moons page ----------------------------------------------------------------------------

  # The moons on a page of their own, when the survey page needs their room for the map: the diagram, centred and no
  # larger than it is beside the properties on the survey page, leaving the table at least half the page if it needs
  # it, then the table.
  def compose_moons_page
    @items = []
    @moons_page = true
    y = compose_header(MARGIN)
    if moon_orbit_image
      table_height = ((subordinate_rows.rows.size + 1) * MOON_ROW_HEIGHT) + HEADING_HEIGHT + SECTION_GAP
      table_height = [table_height, (bottom - y) / 2, TABLE_MIN_HEIGHT].sort[1]
      height = [bottom - y - HEADING_HEIGHT - table_height, column_width].min
      y = within_column(MARGIN + ((content_width - column_width) / 2), column_width) { compose_moon_diagram(y, height) }
    end
    compose_moons(y)
    compose_footer
    @items
  ensure
    @moons_page = false
  end

  # ---- surface map ---------------------------------------------------------------------------

  def map_image
    return @map_image if defined?(@map_image)

    @map_image = PlanetMapImage.for(@world)
  end

  # The map and the port briefing: side by side when that lets the map be larger than with the briefing below it (as
  # when the briefing is long), and otherwise one above the other. The map is left out, for a page of its own, if
  # there is no room for it at a reasonable size either way.
  def compose_map_and_comments(y)
    return if compose_map_beside_comments(y)

    compose_comments(compose_inline_map(y))
  end

  # The map in a column at the left and the briefing in one at the right, each under its heading. Returns whether they
  # were drawn.
  def compose_map_beside_comments(y)
    return false unless map_image && comments_text.present?

    href, aspect = map_image
    room = bottom - y - HEADING_HEIGHT
    map_width = map_column_width(room, aspect, bottom - y - HEADING_HEIGHT)
    briefing_width = content_width - COLUMN_GAP - map_width
    beside = [map_width, room * aspect].min
    return false if beside < content_width * INLINE_MAP_MIN_SHARE || beside <= stacked_map_width(y, aspect)
    return false if briefing_layout(briefing_width, bottom - y - HEADING_HEIGHT).truncated

    @map_inline = true
    within_column(MARGIN, map_width) { place_map(compose_heading(y, 'Surface map'), href, aspect, room) }
    within_column(MARGIN + map_width + COLUMN_GAP, briefing_width) { compose_comments(y) }
    true
  end

  # The map's column is as wide as the map can use, short of leaving the briefing too narrow to be set at full size
  # in the rest, and never narrower than half the page.
  def map_column_width(room, aspect, briefing_height)
    widest = [room * aspect, content_width - COLUMN_GAP - BRIEFING_MIN_WIDTH].min
    widest.step(column_width, -MAP_COLUMN_STEP).find do |width|
      briefing = SvgMarkdownLayout.new(comments_text.to_s.strip, width: content_width - COLUMN_GAP - width,
                                                                 max_height: briefing_height, size: COMMENTS_SIZE)
      !briefing.layout.truncated
    end || column_width
  end

  # How wide the map can be with the briefing below it.
  def stacked_map_width(y, aspect)
    [content_width, stacked_map_room(y) * aspect].min
  end

  def stacked_map_room(y) = bottom - y - HEADING_HEIGHT - comments_height - SECTION_GAP

  def briefing_layout(width, height)
    SvgMarkdownLayout.fit(comments_text.to_s.strip, width: width, max_height: height, size: COMMENTS_SIZE,
                                                    min_size: COMMENTS_MIN_SIZE)
  end

  # The map across the page, above the briefing.
  def compose_inline_map(y)
    return y unless map_image

    href, aspect = map_image
    room = stacked_map_room(y)
    return y if content_width * INLINE_MAP_MIN_SHARE / aspect > room

    @map_inline = true
    place_map(compose_heading(y, 'Surface map'), href, aspect, room) + SECTION_GAP
  end

  def compose_map_page(href, aspect)
    @items = []
    y = compose_heading(compose_header(MARGIN), 'Surface map')
    place_map(y, href, aspect, bottom - y)
    compose_footer
    @items
  end

  # The map as large as will fit the frame's width and `room` high, centred. It has no caption: the form is the world's,
  # so it needs none. Returns the y below it.
  def place_map(top, href, aspect, room)
    image_width = [frame_width, room * aspect].min
    image_height = image_width / aspect
    @items << HandoutCanvas::Image.new(x: left + ((frame_width - image_width) / 2), y: top, width: image_width,
                                       height: image_height, href: href)
    top + image_height
  end
end
