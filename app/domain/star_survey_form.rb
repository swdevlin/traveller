# frozen_string_literal: true

# Composes the Class IV survey of a star as a page of HandoutCanvas primitives for star_systems/handout.svg.erb to draw
# and SvgPdf to turn into a PDF. The World Builder's Handbook has no form of its own for a star, so this adapts its
# Class IV Part P world form (form 0407F-IV PART P; see WorldSurveyForm, which it extends). It is Part S of the Class IV
# form (P for a planet, G for a gas giant, S for a star).
#
# A star has no primary object, travel zone or system age of its own to show: the title block is the star's name (or
# its class, if it has none) over its sector and hex. Then come the star's properties, including its age and its
# habitable zone centre orbit and minimum allowable orbit, its orbit (led by the star it orbits) if it is not the
# primary, and its jump shadow; then, under one heading with the counts of each kind of body on the heading line, the
# star's orbit map (as on its page, so not the objects orbiting a star that orbits it), not to scale, in a column at the
# left, beside a table of the planets, belts and gas giants that orbit it, nearest first. If the table has room for only
# some of them, the last row counts the rest. A star with nothing in orbit has neither. Like the other handouts it is
# for the players, so the port briefing holds the star's player notes, never its referee notes.
class StarSurveyForm < WorldSurveyForm
  TITLE = 'IISS CLASS IV SURVEY · STAR'
  FORM_NUMBER = 'FORM 0407F-IV PART S'

  # The object and its SAH/UWP first, as in the moons table on the world survey and the planetoids table on the belt's.
  # Narrow enough to sit beside the orbit map. No orbit number: the AU says where each body is, as for the planetoids.
  # SAH/UWP is wider, and shrinks to fit, for a gas giant's or a belt's, which are spelled out.
  BODY_COLUMNS = [
    [:object, 'Object', 3.0], [:sah, 'SAH/UWP', 4.2], [:au, 'AU', 2.2], [:eccentricity, 'Ecc', 1.8],
    [:period, 'Period', 2.8]
  ].freeze
  BODY_TEXT_COLUMNS = %i[object sah period].freeze
  BODY_FIT_COLUMNS = %i[sah].freeze
  BODY_ROW_HEIGHT = 5.0
  # Labels on the orbit map, in the map's own pixels: larger than on screen, as the page is read at arm's length.
  ORBIT_MAP_LABEL_PX = 17
  # The kinds of body counted on the heading line, in the order of the Class II/III survey's headline figures.
  BODY_COUNT_TYPES = [['Gas giants', 'GasGiant'], ['Planetoid belts', 'PlanetoidBelt'],
                      ['Terrestrials', 'TerrestrialPlanet']].freeze

  def filename
    "#{world_name.parameterize}-class-iv-star-survey.pdf"
  end

  private

  def title = TITLE
  def form_number = FORM_NUMBER

  # The star's name, or its class if it has no name.
  def heading_name = @world.name.presence || @world.spectral_classification

  # The class goes at the right of the title block only when the title is a name and so does not say it already.
  def header_profile = (['CLASS', @world.spectral_classification] if @world.name.present?)

  def location_line
    parsec = @system&.parsec
    [parsec&.sector&.name, parsec&.hex_code].compact_blank.join(' · ')
  end

  # None: the primary object and the travel zone belong to the star system, and the age to the star's own properties.
  def fields = []

  # A primary star has no orbit, so its properties go beside the jump shadow; otherwise the jump shadow is on a line of
  # its own under the properties and the orbit.
  def section_pairs
    if @parent
      [[['Stellar properties', :stellar_cells], ['Orbit', :star_orbit_cells]], [['Jump shadow', :jump_shadow]]]
    else
      [[['Stellar properties', :stellar_cells], ['Jump shadow', :jump_shadow]]]
    end
  end

  # A star has no map.
  def map_image = nil

  # A star's jump shadow is its own, as on its page; it is not reduced by the shadow of a star it orbits.
  def jump_shadow_distance = @world.jump_shadow
  def jump_shadow_source = nil

  # A star's form is a single page.
  def layout_pages = [compose]

  def compose
    @items = []
    y = compose_header(MARGIN)
    y = compose_fields(y)
    section_pairs.each { |pair| y = compose_section_pair(y, pair) }
    y = compose_orbiting(y)
    compose_comments(y)
    compose_footer
    @items
  end

  # What orbits the star, under one heading with the counts on the heading line, as for a world's moons: the orbit map
  # in a column at the left and the table of the bodies in one at the right, or the table across the page if the map
  # cannot be drawn. Returns the y below the lower of the two.
  def compose_orbiting(y)
    rows = object_rows.rows_orbiting(@world)
    return y if rows.empty?

    top = compose_heading(y, 'Orbiting bodies')
    @items << text(left + frame_width, y + 2.4, count_line(body_count_cells), size: 1.9, fill: :muted, anchor: 'end',
                                                                               spacing: 0.15)
    return compose_body_table(top, rows) unless orbit_map_image

    map_end = within_column(MARGIN, column_width) { compose_orbit_map(top) }
    table_end = within_column(MARGIN + column_width + COLUMN_GAP, column_width) { compose_body_table(top, rows) }
    [map_end, table_end].max
  end

  def compose_body_table(top, rows)
    compose_row_table(top, nil, BODY_COLUMNS, rows, BODY_TEXT_COLUMNS, BODY_ROW_HEIGHT,
                      fit_columns: BODY_FIT_COLUMNS) do |hidden|
      SurveyObjectRows::Row.new(object: "+ #{hidden} more")
    end
  end

  # The map as large as the column allows, short of pushing the port briefing off the page, with NOT TO SCALE under it
  # at its right, as under a world's moon diagram. Returns the y below the caption.
  def compose_orbit_map(top)
    href, aspect = orbit_map_image
    room = bottom - top - comments_reserve - HEADING_HEIGHT - SECTION_GAP
    image_width = [frame_width, room * aspect].min
    image_height = image_width / aspect
    @items << HandoutCanvas::Image.new(x: left + ((frame_width - image_width) / 2), y: top, width: image_width,
                                       height: image_height, href: href)
    caption_x = left + ((frame_width + image_width) / 2)
    @items << text(caption_x, top + image_height + 2.4, 'NOT TO SCALE', size: 1.7, fill: :muted, anchor: 'end')
    top + image_height + HEADING_HEIGHT + SECTION_GAP
  end

  # No distances on the map: the table gives them. Labels in the handout's ink, not the theme accent.
  def orbit_map_image
    return @orbit_map_image if defined?(@orbit_map_image)

    @orbit_map_image = StarOrbitImage.for(@world, show_distances: false, label_fill: @colours.fetch(:ink),
                                                  label_size: ORBIT_MAP_LABEL_PX)
  end

  # How many bodies orbit the star in all, then of each kind.
  def body_count_cells
    bodies = object_rows.bodies_orbiting(@world)
    counts = bodies.map(&:type).tally
    [['Total bodies', bodies.size.to_s]] + BODY_COUNT_TYPES.map { |label, type| [label, counts.fetch(type, 0).to_s] }
  end

  def stellar_cells
    [['Class', @world.spectral_classification], ['Colour', @world.colour.presence],
     ['Temperature (K)', (whole(@world.temperature) if @world.temperature)],
     ['Age (Gyr)', (decimal(@world.age) if @world.age)], ['Mass (☉)', (decimal(@world.mass, MASS_PRECISION) if @world.mass)],
     ['Diameter (☉)', (decimal(@world.diameter, MASS_PRECISION) if @world.diameter)],
     ['Luminosity (☉)', (decimal(@world.luminosity, 4) if @world.luminosity)],
     ['HZCO', decimal(@world.hzco)], ['Minimum allowable orbit', decimal(@world.minimum_allowable_orbit), 2],
     ['Protostar', @world.is_protostar ? 'Yes' : nil], ['Companion', @world.companion&.spectral_classification],
     ['Stars in orbit', @world.stars.map(&:spectral_classification).join(', ').presence, 2]]
  end

  # The orbit, led by the star it is around, in the same order as a world's. Nothing for a primary star, which orbits
  # nothing.
  def star_orbit_cells
    return [] unless @parent

    [['Star', primary_star_text, 2], ['Orbit#', decimal(@world.orbit)], ['AU', decimal(@world.au, 3)],
     ['Eccentricity', decimal(@world.eccentricity)], ['Inclination', degrees(@world.inclination)],
     ['Period', period_text], ['Periapsis (au)', decimal(@world.periapsis)],
     ['Apoapsis (au)', decimal(@world.apoapsis)]]
  end

  def object_rows = @object_rows ||= SurveyObjectRows.new(@system, whole_days: true, spelled_out: true)

  # The nearest are the ones the table lists when it has room for only some.
  def capped_rows(rows, capacity)
    return rows if rows.size <= capacity

    rows.first(capacity - 1) + [yield(rows.size - (capacity - 1))]
  end
end
