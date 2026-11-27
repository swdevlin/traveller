# frozen_string_literal: true

# Composes the Class IV survey of a gas giant as a page of HandoutCanvas primitives for star_systems/handout.svg.erb to
# draw and SvgPdf to turn into a PDF. The World Builder's Handbook has no form of its own for a gas giant, so this
# adapts its Class IV Part P world form (form 0407F-IV PART P; see WorldSurveyForm, which it extends): orbit, size,
# rotation, jump shadow and a count of the moons, with a diagram of the orbits of all the moons, then a table of
# the moons. It is Part G of the Class IV form (P for a planet, G for a gas giant). A gas giant has no surface, so there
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
  DIAGRAM_MIN_HEIGHT = 40.0
  # The room the diagram leaves for the moons table below it, so that a tall diagram cannot squeeze it out.
  TABLE_MIN_HEIGHT = 30.0
  # The room kept under the diagram for the moon count.
  COUNT_HEIGHT = 14.0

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

  # Two columns. The left has the gas giant's own properties, with its jump shadow under the rotation; the right has the
  # moons: a diagram of their orbits and, under it, how many there are.
  LEFT_SECTIONS = [['Orbit', :orbit_cells], ['Size', :giant_size_cells], ['Rotation', :rotation_cells],
                   ['Jump shadow', :jump_shadow]].freeze
  private_constant :LEFT_SECTIONS

  def compose_sections(y)
    column_width = (content_width - COLUMN_GAP) / 2
    right_x = MARGIN + column_width + COLUMN_GAP
    left_end = within_column(MARGIN, column_width) do
      LEFT_SECTIONS.reduce(y) { |top, (title, source)| compose_one_section(top, title, source) }
    end
    right_end = within_column(right_x, column_width) { compose_moons_column(y, left_end) }
    [left_end, right_end].max
  end

  def compose_moons_column(y, left_end)
    return compose_section(y, 'Moon count', moon_count_cells) unless moon_orbit_image

    compose_section(compose_moon_diagram(y, left_end), 'Moon count', moon_count_cells)
  end

  # The diagram as large as the column and the room beside the left column allow, centred under its heading.
  def compose_moon_diagram(y, left_end)
    href, aspect = moon_orbit_image
    top = compose_heading(y, 'Moon orbits')
    @items << text(left + frame_width, y + 2.4, 'NOT TO SCALE', size: 1.7, fill: :muted, anchor: 'end')
    room = [bottom - top - comments_reserve - TABLE_MIN_HEIGHT - COUNT_HEIGHT, [left_end - top, DIAGRAM_MIN_HEIGHT].max].min
    image_width = [frame_width, room * aspect].min
    image_height = image_width / aspect
    @items << HandoutCanvas::Image.new(x: left + ((frame_width - image_width) / 2), y: top, width: image_width,
                                       height: image_height, href: href)
    top + image_height + SECTION_GAP
  end

  def moon_orbit_image
    return @moon_orbit_image if defined?(@moon_orbit_image)

    @moon_orbit_image = MoonOrbitImage.for(@world, significant_only: false, label: false)
  end

  def subordinates_title = 'Moons'

  # The orbit is in kilometres only, not also in planetary diameters.
  def moon_columns = MOON_COLUMNS.reject { |key, *| key == :orbit_pd }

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
