# frozen_string_literal: true

# Composes the Class IV survey of a gas giant as a page of HandoutCanvas primitives for star_systems/handout.svg.erb to
# draw and SvgPdf to turn into a PDF. The World Builder's Handbook has no form of its own for a gas giant, so this
# adapts its Class IV Part P world form (form 0407F-IV PART P; see WorldSurveyForm, which it extends): orbit, size,
# rotation and jump shadow, with a diagram of the orbits of all the moons, then the moons: a count of them over a table. It is Part G of the Class IV form (P for a planet, G for a gas giant). A gas giant has no surface, so there
# are no atmosphere, hydrographics, life or resource sections and no map.
#
# The moons are listed in order of their distance from the gas giant. If the table has room for only some of them, the
# largest sizes are listed first (and, within a size, the nearest), as for a belt's planetoids, and the last row counts
# the rest. Like the other handouts it is for the players, so the port briefing holds the gas giant's player notes,
# never its referee notes.
class GasGiantSurveyForm < WorldSurveyForm
  TITLE = 'IISS CLASS IV SURVEY · GAS GIANT'
  FORM_NUMBER = 'FORM 0407F-IV PART G'
  # The diagram is at least this tall, in millimetres, even if the sections beside it are short.
  # Moon names on the diagram, in the map's own pixels: larger than on screen, as the page is read at arm's length.
  MOON_LABEL_PX = 17
  DIAGRAM_MIN_HEIGHT = 40.0
  # The room the diagram leaves for the moons table below it, so that a tall diagram cannot squeeze it out.
  TABLE_MIN_HEIGHT = 30.0

  def filename
    "#{world_name.parameterize}-class-iv-gas-giant-survey.pdf"
  end

  private

  def title = TITLE
  def form_number = FORM_NUMBER

  # Just the sector and hex address.
  def location_line
    parsec = @world.parsec || @system&.parsec
    [parsec&.sector&.name, parsec&.hex_code].compact_blank.join(' · ')
  end

  # No row of fields under the title: the system's age and travel zone are left to the system form, and the star the
  # gas giant orbits is in the orbit section.
  def fields = []

  # The orbit, led by the star it is around.
  def orbit_cells
    [['Star', primary_star_text, 2]] + super
  end

  # The star's name, if it has one, and its class. A long name is shortened, never the class.
  def primary_star_text
    return BLANK unless @parent.is_a?(Star)

    classification = @parent.spectral_classification
    return classification if @parent.name.blank?

    name = @parent.name.truncate([FIELD_MAX_CHARACTERS - classification.length - 3, 1].max)
    "#{name} (#{classification})"
  end

  # Two columns. The left has the gas giant's own properties, with its jump shadow under the rotation; the right has the
  # moons: a diagram of their orbits.
  LEFT_SECTIONS = [['Size', :giant_size_cells], ['Orbit', :orbit_cells], ['Rotation', :rotation_cells],
                   ['Jump shadow', :jump_shadow]].freeze
  private_constant :LEFT_SECTIONS

  def compose_sections(y)
    column_width = (content_width - COLUMN_GAP) / 2
    right_x = MARGIN + column_width + COLUMN_GAP
    left_end = within_column(MARGIN, column_width) do
      LEFT_SECTIONS.reduce(y) { |top, (title, source)| compose_one_section(top, title, source) }
    end
    right_end = within_column(right_x, column_width) { compose_moon_diagram(y, left_end) }
    [left_end, right_end].max
  end

  # The diagram as large as the column and the room beside the left column allow, centred under its heading.
  def compose_moon_diagram(y, left_end)
    return y unless moon_orbit_image

    href, aspect = moon_orbit_image
    top = y + HEADING_HEIGHT
    room = [bottom - top - comments_reserve - TABLE_MIN_HEIGHT, [left_end - top, DIAGRAM_MIN_HEIGHT].max].min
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
    @moon_orbit_image = MoonOrbitImage.for(@world, significant_only: false, label: false,
                                         show_distances: false, label_fill: @colours.fetch(:ink), label_size: MOON_LABEL_PX, trim: true)
  end

  # The moons: their count over the table of them.
  def compose_subordinates(y)
    return y if subordinate_rows.rows.empty?

    top = compose_heading(y, 'Moons')
    @items << text(left + frame_width, y + 2.4, moon_count_line, size: 1.9, fill: :muted, anchor: 'end', spacing: 0.15)
    compose_row_table(top, nil, moon_columns, subordinate_rows.rows, MOON_TEXT_COLUMNS, MOON_ROW_HEIGHT) do |hidden|
      SurveySubordinateRows::Row.new(object: "+ #{hidden} more")
    end
  end

  # The orbit is in kilometres only, not also in planetary diameters, and the first column names the moon.
  def moon_columns
    MOON_COLUMNS.reject { |key, *| key == :orbit_pd }
                .map { |key, label, width| [key, key == :object ? 'Moon' : label, width] }
  end

  # A gas giant has no map.
  def map_image = nil

  # The class is in the size section, so there is no profile at the right of the title block.
  def header_profile = nil

  def giant_size_cells
    diameter = @world.diameter
    [['Class', "#{@world.code} — #{GasGiant::SIZES[@world.code]}", 2],
     ['Diameter (km)', (whole(diameter) if diameter), 2],
     ['Diameter (⊕)', (decimal(diameter / EARTH_DIAMETER_KM, 1) if diameter)],
     ['Mass (⊕)', (decimal(@world.mass, 1) if @world.mass)]]
  end

  # The counts on one line, at the right of the heading.
  def moon_count_line
    moon_count_cells.select { |_, value| value.present? }.map { |label, value| "#{label.upcase}: #{value}" }.join('  ·  ')
  end

  # How many moons there are in all, of size 1 or larger, and of size S, and of size 0 if there are any, and rings.
  def moon_count_cells
    counts = subordinate_rows.size_counts
    larger = counts.reject { |size, _| %w[0 S].include?(size) }.values.sum
    cells = [['Total moons', subordinate_rows.moons.size.to_s], ['Size 1+', larger.to_s],
             ['Size S', counts.fetch('S', 0).to_s]]
    cells << ['Size 0', counts['0'].to_s] if counts['0']
    cells << ['Rings', @world.rings.count.to_s] if @world.rings.exists?
    cells
  end
end
