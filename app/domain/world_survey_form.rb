# frozen_string_literal: true

# Composes the IISS Class IV Part P Survey form (form 0407F-IV PART P, from the World Builder's Handbook), the detailed
# physical survey of a world, as pages of HandoutCanvas primitives for star_systems/handout.svg.erb to draw and
# SvgPdf to turn into a PDF.
#
# It is laid out like the system overview (see SurveyFormLayout) with a section for each part of the Handbook's form.
# The title block has just the sector and hex, with no row of fields under it: the system's age and travel zone are left
# to the system form, and the star the world orbits leads the orbit section. The form flows from page one onto page two,
# and no further (see layout_pages): the surface map, if one has been generated or uploaded, across the top of page one;
# the sections, two side by side, those of the UWP first in its order (starport, size, atmosphere, hydrographics,
# population, government, law level and tech level) and always on page one, then orbit, rotation, jump shadow,
# temperature, life, and resources and habitability; the major cities, with the last few of those sections above them in
# a column at the left and a diagram of the orbits of all the world's moons in the column beside them (see
# stack_sections); the moons table, with their counts on the heading line; and the port briefing. A section is left out
# where the world has nothing to put in it. Like the other handouts it is for the players, so the port briefing holds
# the world's player notes, never its referee notes, and ratings are given in words. The survey dates are left blank to be
# written in.
class WorldSurveyForm
  include SurveyFormLayout
  include SurveyFormCells
  include SurveyFormatting
  include JumpShadowMath

  TITLE = 'IISS CLASS IV SURVEY'
  FORM_NUMBER = 'FORM 0407F-IV PART P'

  # The orbit is in kilometres only, not also in planetary diameters.
  MOON_COLUMNS = [
    [:object, 'Moon', 3.0], [:sah, 'UWP/SAH', 3.0], [:orbit_km, 'Orbit (km)', 2.6],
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
  # Slack, in millimetres, for the rounding in sums of positions, so that a part that fits exactly is taken to fit.
  LAYOUT_TOLERANCE = 0.01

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

  attr_reader :width, :height

  def initialize(world, campaign, theme: nil)
    @world = world
    @system = world.star_system
    @parent = world.orbiting
    @campaign = campaign
    @height, @width = portrait_size(campaign)
    @colours = colours_for(theme)
  end

  # The form's pages: one, or two if it does not all fit on one.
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

  # The body's own allegiance, or its system's if it has none.
  def allegiance = @world.allegiance || super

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

  # The map is never taller than this share of the page below the title block, so that the survey starts on page one.
  MAP_MAX_PAGE_SHARE = 0.55
  # The map is made smaller by this share of its full size at a time until the form fits (see layout_pages).
  MAP_SHRINK_STEP = 0.1
  # The form never runs to more pages than this.
  MAX_PAGES = 2
  private_constant :MAP_MAX_PAGE_SHARE, :MAP_SHRINK_STEP, :MAX_PAGES

  # The form flows from the top of page one onto page two, in order: the surface map, the sections, the major cities
  # with the moon diagram beside them, the moons table, and the port briefing. A part that does not fit in what is
  # left of page one starts page two; on page two, where there is nowhere further to go, the tables are cut short to
  # fit, the moons before the cities, as the map matters most and the cities more than the moons. The sections of the
  # UWP are always on page one, and the sections all on the two pages: the map is made smaller until they are. Each
  # page is a list of items.
  def layout_pages
    fallback = nil
    map_widths.each do |share|
      pages = flow(share)
      return pages unless @overflowed || @uwp_spilled

      fallback ||= pages unless @uwp_spilled
    end
    fallback || @pages_items
  end

  # The shares of its full size to try the map at: as large as it can be, then smaller, down to the smallest share it
  # is shown at. Just one, which is ignored, without a map.
  def map_widths
    return [nil] unless map_image

    1.0.step(INLINE_MAP_MIN_SHARE, -MAP_SHRINK_STEP).to_a.push(INLINE_MAP_MIN_SHARE).uniq
  end

  def flow(map_share)
    @pages_items = []
    @overflowed = @uwp_spilled = false
    @map_share = map_share
    y = start_page
    flow_blocks.each do |block, uwp|
      y = place(y, &block)
      @uwp_spilled ||= uwp && @pages_items.size > 1
    end
    y = place(y) { |at| compose_subordinates(compose_stack_and_diagram(at)) }
    place(y) { |at| compose_flowing_comments(at) } if comments_text.present?
    @pages_items.each do |items|
      @items = items
      compose_footer
    end
    @pages_items
  end

  # A fresh page with its title block. Returns the y below it.
  def start_page
    @items = []
    @pages_items << @items
    compose_fields(compose_header(MARGIN))
  end

  def last_page? = @pages_items.size >= MAX_PAGES

  # The map, then the sections, each pair of them a part on its own, with whether it holds a section of the UWP.
  def flow_blocks
    blocks = []
    blocks << [->(y) { compose_flowing_map(y) }, false] if map_image
    pairs = section_pairs
    if diagram_beside_column?
      blocks << [->(y) { compose_column_and_diagram(y) }, false]
    else
      flowing = (column_sections + pairs.flatten(1)).select { |section| section_shown?(section) }
      pairs = (flowing - stack_sections).each_slice(2)
    end
    pairs.each do |pair|
      blocks << [->(y) { compose_section_pair(y, pair) }, pair.any? { |_, source| UWP_SOURCES.include?(source) }]
    end
    blocks
  end

  # Draws the part at `y`, or at the top of a new page if it does not fit in what is left of this one and there can be
  # another. Returns the y below it.
  def place(y, &block)
    unless last_page? || fits?(y, &block)
      y = start_page
    end
    finish = block.call(y)
    @overflowed ||= finish > bottom + LAYOUT_TOLERANCE
    finish
  end

  # Whether the part fits below `y` as it is, with no table cut short or squeezed. Nothing is drawn.
  def fits?(y)
    saved = @items
    @items = []
    @table_crowded_out = @cities_crowded_out = @squeezed = false
    finish = yield(y)
    finish <= bottom + LAYOUT_TOLERANCE && !(@table_crowded_out || @cities_crowded_out || @squeezed)
  ensure
    @items = saved
  end

  # The briefing at full size if it fits; on the last page it is made smaller to fit what is left. Returns the y below
  # it at full size.
  def compose_flowing_comments(y)
    compose_comments(y)
    y + comments_height
  end

  # The map across the top of page one, as wide as the page and no taller than MAP_MAX_PAGE_SHARE of it, or the share
  # of that size being tried. Returns the y below it.
  def compose_flowing_map(y)
    href, aspect = map_image
    top = compose_heading(y, 'Surface map')
    room = [content_width / aspect, (bottom - top) * MAP_MAX_PAGE_SHARE].min * @map_share
    place_map(top, href, aspect, room) + SECTION_GAP
  end

  # ---- sections ------------------------------------------------------------------------------

  # The sections in the order of the UWP, then the world's other properties, two side by side. Jump shadow is not a
  # list of cells, so it is drawn by compose_jump_shadow.
  SECTIONS = [['Starport', :starport_cells], ['Size', :size_cells], ['Atmosphere', :atmosphere_cells],
              ['Hydrographics', :hydrographics_cells], ['Population', :population_cells],
              ['Government', :government_cells], ['Law level', :law_level_cells], ['Tech level', :tech_level_cells],
              ['Orbit', :orbit_cells], ['Rotation', :rotation_cells], ['Jump shadow', :jump_shadow],
              ['Temperature', :temperature_cells], ['Life', :life_cells],
              ['Resources and habitability', :assessment_cells]].freeze
  # The sections of the UWP, which are always on page one.
  UWP_SOURCES = %i[starport_cells size_cells atmosphere_cells hydrographics_cells population_cells government_cells
                   law_level_cells tech_level_cells].freeze
  # Sections that keep to a column even on their own: their tables are no clearer wider.
  COLUMN_ONLY_SOURCES = %i[jump_shadow cities].freeze
  private_constant :SECTIONS, :UWP_SOURCES, :COLUMN_ONLY_SOURCES

  # No column of sections beside the moon diagram: it is beside the last sections and the cities instead.
  def column_sections = []

  # The sections with something to show, paired in order, so that they flow up to fill the place of any left out. A
  # section left on its own at the end has the whole width of the page, unless it keeps to a column.
  def section_pairs = sections.select { |section| section_shown?(section) }.each_slice(2).to_a

  def sections = SECTIONS

  # Whether a section has anything to show. The jump shadow has nothing without a shadow, and the cities nothing
  # without cities.
  def section_shown?((_, source))
    case source
    when :jump_shadow then jump_shadow_distance&.positive?
    when :cities then city_rows.any?
    else send(source).any?
    end
  end

  # Whether the moon diagram is beside a column of sections (as on a gas giant's form) rather than beside the cities.
  def diagram_beside_column? = moon_orbit_image.present? && column_sections.any?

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

  # The cities after the sections, unless they are a section themselves (as on a belt's form).
  def flowing_cities? = city_rows.any? && sections.none? { |_, source| source == :cities }

  # The moon diagram after the sections, unless it is beside the column of sections (as on a gas giant's form).
  def flowing_diagram? = !diagram_beside_column? && subordinate_rows.rows.any? && moon_orbit_image.present?

  # The last of the sections that are not of the UWP, which go in a column at the left above the cities, with the moon
  # diagram in the column beside them: as many, from the last, as keep the column no taller than the diagram can be at
  # the column's full width. None without a diagram there.
  def stack_sections
    return @stack_sections if defined?(@stack_sections)
    return @stack_sections = [] unless flowing_diagram?

    target = column_width / moon_orbit_image.last
    height = flowing_cities? ? column_height { |y| compose_cities(y, 'Major cities') } : 0.0
    candidates = (column_sections + section_pairs.flatten(1)).select { |section| section_shown?(section) }
                                                            .reverse.take_while { |_, source| UWP_SOURCES.exclude?(source) }
    @stack_sections = candidates.take_while do |title, source|
      section_height = column_height { |y| compose_one_section(y, title, source) }
      next false if height + section_height > target

      height += section_height
    end.reverse
  end

  # How tall the block draws in a column, measured without drawing it.
  def column_height
    saved = @items
    @items = []
    within_column(MARGIN, column_width) { yield(MARGIN) } - MARGIN
  ensure
    @items = saved
  end

  # The stacked sections and the cities in a column at the left, with the moon diagram in the column beside them, as
  # tall as they are (up to the column's width) and centred on them; or the diagram centred on the page with nothing
  # beside it, as large as the column. Without a diagram, just the cities in the column. Returns the y below them.
  def compose_stack_and_diagram(y)
    stacked = stack_sections.any? || flowing_cities?
    left_end = within_column(MARGIN, column_width) do
      below = stack_sections.reduce(y) { |top, (title, source)| compose_one_section(top, title, source) }
      flowing_cities? ? compose_cities(below, 'Major cities', below: subordinates_min_height) : below
    end
    return left_end unless flowing_diagram?

    x = stacked ? MARGIN + column_width + COLUMN_GAP : MARGIN + ((content_width - column_width) / 2)
    # The diagram's block is its image with a heading's height above it and its caption and a gap below.
    beside = left_end - y - (2 * HEADING_HEIGHT) - SECTION_GAP
    height = stacked ? beside.clamp(DIAGRAM_MIN_HEIGHT, column_width) : column_width
    image_height = [height, column_width / moon_orbit_image.last].min
    offset = stacked ? [(beside - image_height) / 2, 0].max : 0.0
    [left_end, within_column(x, column_width) { compose_moon_diagram(y + offset, height) }].max
  end

  # The diagram, centred with no heading, as large as the frame's width and `height` allow, but never so large that it
  # leaves the moons table too little room below it.
  def compose_moon_diagram(y, height)
    href, aspect = moon_orbit_image
    top = y + HEADING_HEIGHT
    wanted = [height, DIAGRAM_MIN_HEIGHT].max
    room = [bottom - top - comments_reserve - TABLE_MIN_HEIGHT, wanted].min
    @squeezed = true if room < wanted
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

  # Returns the y below the lower of the two. A section on its own has the whole width of the page, except those that
  # keep to a column.
  def compose_section_pair(y, pair)
    return compose_one_section(y, *pair.first) if pair.one? && COLUMN_ONLY_SOURCES.exclude?(pair.first.last)

    pair.each_with_index.map do |(title, source), index|
      within_column(MARGIN + (index * (column_width + COLUMN_GAP)), column_width) do
        compose_one_section(y, title, source)
      end
    end.max
  end

  def compose_one_section(y, title, source)
    case source
    when :jump_shadow then compose_jump_shadow(y, title)
    when :cities then compose_cities(y, title)
    else compose_section(y, title, send(source))
    end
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

  # Where each UWP section's code is in the UWP, such as B42357B-B: the tech level is after the dash.
  UWP_POSITIONS = { 'Starport' => 0, 'Size' => 1, 'Atmosphere' => 2, 'Hydrographics' => 3, 'Population' => 4,
                    'Government' => 5, 'Law level' => 6, 'Tech level' => 8 }.freeze
  # The readout box for a section's UWP code, in millimetres: it sits on the heading's rule at its right end.
  READOUT_WIDTH = 4.0
  READOUT_HEIGHT = 3.0
  READOUT_SIZE = 2.2
  READOUT_STROKE = 0.2
  PAPER = '#ffffff'
  private_constant :UWP_POSITIONS, :READOUT_WIDTH, :READOUT_HEIGHT, :READOUT_SIZE, :READOUT_STROKE, :PAPER

  # A section of the UWP has its code from the UWP in a readout box at the right end of its heading's rule.
  def compose_heading(y, title)
    below = super
    code = uwp_code(title)
    compose_readout(y, code) if code
    below
  end

  def uwp_code(title)
    position = UWP_POSITIONS[title]
    uwp = @world.try(:uwp).to_s
    code = position && uwp[position]
    code unless code.nil? || code == '-'
  end

  # The code in the display font, in the heading's colour, in a box outlined like the rule it stands on, which it hides
  # behind it.
  def compose_readout(y, code)
    rule = y + 3.6
    x = left + frame_width - READOUT_WIDTH
    top = rule + RULE_WIDTH - READOUT_HEIGHT
    @items << HandoutCanvas::Rect.new(x: x, y: top, width: READOUT_WIDTH, height: READOUT_HEIGHT, fill: PAPER,
                                      stroke: colour_for(:rule), stroke_width: READOUT_STROKE)
    @items << text(x + (READOUT_WIDTH / 2), top + (READOUT_HEIGHT / 2) + (READOUT_SIZE * 0.36), code,
                   size: READOUT_SIZE, font: :display, weight: 'bold', fill: :accent, anchor: 'middle')
  end

  # The label and value shown at the right of the title block, if there is one: the UWP of a world.
  def header_profile
    uwp = @world.uwp.presence
    ['UWP/SAH', uwp] if uwp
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
    [['Type', helpers.atmosphere_description(code)],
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

    [['Coverage', helpers.hydrographics_coverage(hydrographics)],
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
    [['Total', helpers.population_display(@world.population_code, @world.census_population), 2],
     ['Major city population', (major_cities && whole(major_cities)), 2]]
  end

  # The kind of government by name rather than code, and what it means. Its breakdown (authority, centralisation and
  # structure) is for the referee, so it is left out. Nothing for a world without one.
  def government_cells
    return [] if @world.no_government?

    code = @world.government_code
    record = code && Government.find_by(code: code)
    [['Type', record&.government_type, 2], ['Description', record&.description, 2]]
  end

  # What the law level means, in a sentence or two across the section, as for a taint: the weapons and armour it
  # restricts, then its criminal law. Its code is in the heading's readout. Nothing for a world without law.
  def law_level_cells
    code = @world.law_level_code
    return [] if @world.no_law_level? || code.nil?

    [['Description', law_text(code), grid_columns]]
  end

  # Such as "Weapons: shotguns and all other ranged firearms. Armour: C2. Insignificant crimes prosecuted." Weapons and
  # armour with the same restriction share it.
  def law_text(code)
    record = LawLevel.find_by(code: code)
    weapons, armour, criminal = %i[weapons armour criminal_law].map { |column| law_restriction(record, code, column) }
    shared = weapons && weapons == armour
    parts = shared ? ["Weapons and armour: #{weapons}"] : [weapons && "Weapons: #{weapons}", armour && "Armour: #{armour}"]
    (parts << criminal).compact.map { |part| part.end_with?('.') ? part : "#{part}." }.join(' ').presence
  end

  # What the level says in `column` (weapons, armour or criminal law). The reference table describes these only up to a
  # point; a level beyond the highest it describes has that highest level's text, the closest there is.
  def law_restriction(record, code, column)
    text = record&.public_send(column).presence
    return text if text

    highest = LawLevel.where.not(column => [nil, '']).order(:code).last
    highest.public_send(column) if highest && code > highest.code
  end

  # The tech level's name and a description of its era, in a sentence across the section, as for the law level, such
  # as "Pre-Stellar — Interplanetary. Other worlds reachable." Its code is in the heading's readout. Nothing for a world
  # without one.
  def tech_level_cells
    code = @world.tech_level_code
    return [] if @world.no_tech_level? || code.nil?

    record = TechLevel.find_by(code: code)
    text = [record&.descriptor.presence, record&.short_description.presence].compact.join(' — ').presence
    [['Description', text, grid_columns]]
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

  # ---- cities --------------------------------------------------------------------------------

  CITY_COLUMNS = [[:name, 'City', 3.0], [:type, 'Type', 3.4], [:capital, 'Capital', 2.2],
                  [:population, 'Population', 2.0]].freeze
  CITY_TEXT_COLUMNS = %i[name type capital].freeze
  # The type can be long for a column, so it is shrunk to fit its cell rather than widening the table.
  CITY_FIT_COLUMNS = %i[type].freeze
  # The type and capital columns are left out when no city has either.
  CITY_OPTIONAL_COLUMNS = %i[type capital].freeze
  CITY_ROW_HEIGHT = 5.0
  CityRow = Struct.new(:name, :type, :capital, :population, keyword_init: true)
  private_constant :CITY_COLUMNS, :CITY_TEXT_COLUMNS, :CITY_FIT_COLUMNS, :CITY_OPTIONAL_COLUMNS, :CITY_ROW_HEIGHT, :CityRow

  # The world's major cities, largest first. An unnamed city is numbered by its place in that order, as on the world's
  # page. A standard city has no type shown, as on the world's page. None for a body that cannot have cities.
  def city_rows
    return @city_rows ||= [] unless @world.respond_to?(:cities)

    @city_rows ||= @world.cities.largest_first.order(:id).each_with_index.map do |city, index|
      CityRow.new(name: city.name.presence || "City #{index + 1}",
                  type: (city.city_type.present? ? city.type_label : ''), capital: city.capital_label.to_s,
                  population: whole(city.population))
    end
  end

  def city_columns
    CITY_COLUMNS.reject do |key, _, _|
      CITY_OPTIONAL_COLUMNS.include?(key) && city_rows.all? { |row| row.public_send(key).empty? }
    end
  end

  # The major cities, largest first, with how many there are on the heading line. If the page has room for only some
  # of them, the largest are listed and the last row counts the rest. Nothing if there are none; if there is no room
  # for them at all, that is noted so that they can go on the next page. `below` is room to leave under the table for
  # what must follow it on the same page. Returns the y below it.
  def compose_cities(y, title, below: 0.0)
    rows = city_rows
    return y if rows.empty?

    unless room_for_rows?(y + HEADING_HEIGHT + below, rows)
      @cities_crowded_out = true
      return y
    end

    top = compose_heading(y, title)
    count = count_line([['Total cities', rows.size.to_s]])
    @items << text(left + frame_width, y + 2.4, count, size: 1.9, fill: :muted, anchor: 'end', spacing: 0.15)
    # The room left below is taken from the table's own, as though the table started that much lower.
    fitting_top = top + below
    capacity = row_capacity(fitting_top)
    rows = rows.first(capacity - 1) + [CityRow.new(name: "+ #{rows.size - (capacity - 1)} more")] if rows.size > capacity
    compose_table(top, city_columns, rows, row_height: fitted_row_height(fitting_top, rows, CITY_ROW_HEIGHT),
                                           text_columns: CITY_TEXT_COLUMNS, fit_columns: CITY_FIT_COLUMNS) + SECTION_GAP
  end

  # The room the cities leave for the moons table that follows them on the same page: the least it can be cut to (see
  # room_for_rows?), so that a long list of cities cuts the moons short rather than crowding them out. None without
  # moons.
  def subordinates_min_height
    rows = subordinate_rows.rows
    return 0.0 if rows.empty?

    HEADING_HEIGHT + (([rows.size, MIN_CAPPED_ROWS].min + 1) * MIN_ROW_HEIGHT) + SECTION_GAP + LAYOUT_TOLERANCE
  end

  # ---- subordinates --------------------------------------------------------------------------

  def subordinate_rows = @subordinate_rows ||= SurveySubordinateRows.new(@world)

  def compose_subordinates(y) = compose_moons(y)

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

    @squeezed = true
    subordinate_rows.largest(capacity - 1) + [yield(rows.size - (capacity - 1))]
  end

  # A table under a heading, with the rows made shorter, down to a limit, to fit the room below it, and the block
  # given the number of rows that still do not fit to make a last row that says so. Returns the y below it.
  def compose_row_table(y, title, columns, rows, text_columns, row_height, fit_columns: [])
    return y if rows.empty?

    return crowd_out_table(y) unless room_for_rows?(title ? y + HEADING_HEIGHT : y, rows)

    top = title ? compose_heading(y, title) : y
    rows = capped_rows(rows, row_capacity(top)) { |hidden| yield hidden }

    compose_table(top, columns, rows, row_height: fitted_row_height(top, rows, row_height),
                                      text_columns: text_columns, fit_columns: fit_columns) + SECTION_GAP
  end

  # The row height for the rows below the top: `row_height`, or less if that leaves too little room. A table that is
  # made shorter, or cut short (see capped_rows), is noted as squeezed, so that it can be moved to the next page instead.
  def fitted_row_height(top, rows, row_height)
    available = bottom - top - comments_reserve - SECTION_GAP
    fitted = [row_height, available / (rows.size + 1)].min
    @squeezed = true if fitted < row_height
    fitted
  end

  # How many rows, after the row of headings, fit below the top at the smallest row height.
  def row_capacity(top) = ((bottom - top - comments_reserve - SECTION_GAP) / MIN_ROW_HEIGHT).floor - 1

  # Whether the rows fit below the top, all of them or cut short to the fewest a table can be cut to.
  def room_for_rows?(top, rows) = rows.size <= row_capacity(top) || row_capacity(top) >= MIN_CAPPED_ROWS

  # A table with no room for it is left out, and noted, so that it can be moved to the next page. Returns the y,
  # unchanged.
  def crowd_out_table(y)
    @table_crowded_out = true
    y
  end

  # The room a table leaves below it for the port briefing, so that a long table cannot push it off the page: on the
  # last page, which the briefing cannot move on from, or on a form laid out as a single page (see StarSurveyForm).
  def comments_reserve
    return 0.0 if comments_text.blank?

    @pages_items.nil? || last_page? ? COMMENTS_MIN_HEIGHT : 0.0
  end

  # ---- surface map ---------------------------------------------------------------------------

  def map_image
    return @map_image if defined?(@map_image)

    @map_image = PlanetMapImage.for(@world)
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
