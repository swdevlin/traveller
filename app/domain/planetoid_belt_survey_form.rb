# frozen_string_literal: true

# Composes the IISS Class IV Part P.B Survey form (form 0407K-IV PART P.B, from the World Builder's Handbook), the
# detailed physical survey of a planetoid belt, as a page of HandoutCanvas primitives for star_systems/handout.svg.erb
# to draw and SvgPdf to turn into a PDF.
#
# It is laid out like the world survey (see WorldSurveyForm), which it extends: the sections of the UWP, as on the world
# survey but for size, which for a belt is always 0 (each always shown, saying None if the belt has nothing for it),
# then the orbit (led by the star), the composition (a pie of its metallic, stony, carbonaceous and other planetoids,
# each labelled with its share, and its resource rating), the jump shadow and
# its major cities, two side by side, then a table of the planetoids recorded for the belt, in order of their distance
# from the star, with their counts (in all, of size 1 or larger, and of size S) on the heading line, as for a world's
# moons. If the table has room for only some of them, the largest sizes are listed first and the last row counts the
# rest. A belt has no map. Like the other handouts it is for the players, so ratings are given in words, and the port
# briefing holds the belt's player notes, never its referee notes.
class PlanetoidBeltSurveyForm < WorldSurveyForm
  TITLE_SUFFIX = 'CLASS IV SURVEY'
  FORM_NUMBER = 'FORM 0407K-IV PART P.B'

  # In the same order, and with the same units, as the moons table on the world survey. No orbit number: the AU says
  # where each planetoid is.
  BODY_COLUMNS = [
    [:object, 'Object', 3.0], [:sah, 'UWP/SAH', 3.0], [:au, 'AU', 2.2],
    [:eccentricity, 'Ecc', 1.8], [:diameter, 'Diameter (km)', 2.2], [:density, 'Density (⊕)', 2.0],
    [:mass, 'Mass (⊕)', 2.4], [:period, 'Period', 2.8]
  ].freeze
  BODY_TEXT_COLUMNS = %i[object sah period].freeze
  BODY_ROW_HEIGHT = 5.0

  def filename
    "#{world_name.parameterize}-class-iv-belt-survey.pdf"
  end

  private

  def form_number = FORM_NUMBER

  # The sections of the UWP, as on the world survey but for size (a belt's is always 0), then the orbit, the
  # composition, the jump shadow and the major cities, two side by side. The sections of the UWP are always shown; any
  # other the belt has nothing for is left out, and the rest flow up to fill its place.
  SECTIONS = [['Starport', :starport_cells], ['Atmosphere', :atmosphere_cells],
              ['Hydrographics', :hydrographics_cells], ['Population', :population_cells],
              ['Government', :government_cells], ['Law level', :law_level_cells], ['Tech level', :tech_level_cells],
              ['Orbit', :orbit_cells], ['Composition', :composition], ['Jump shadow', :jump_shadow],
              ['Major cities', :cities]].freeze
  # The sections of the UWP, which are always shown: saying None, under the heading, when the belt has nothing for one.
  ALWAYS_SHOWN_SOURCES = %i[starport_cells atmosphere_cells hydrographics_cells population_cells government_cells
                            law_level_cells tech_level_cells].freeze
  NONE = 'None'
  private_constant :SECTIONS, :ALWAYS_SHOWN_SOURCES, :NONE

  # No column beside a moon diagram: all the sections are in pairs.
  def column_sections = []
  def sections = SECTIONS

  # A belt has no map.
  def map_image = nil

  def planetoid_rows = @planetoid_rows ||= SurveyPlanetoidRows.new(@world)

  # A belt has no atmosphere or hydrographics to speak of, so these sections just say None.
  def atmosphere_cells = []
  def hydrographics_cells = []

  # The orbit, led by the star it is around.
  def orbit_cells
    [['Star', primary_star_text, 2], ['Orbit#', decimal(@world.orbit)], ['Average AU', decimal(@world.au, 3)],
     ['Span (orbits)', decimal(@world.span)], ['Average period', period(@world.period)],
     ['HZCO deviation', decimal(@world.effective_hzco_deviation)]]
  end

  # The belt's make-up by type of planetoid, in the pie and its labels, named for players rather than by letter.
  COMPOSITION = [[:m_type, 'Metallic'], [:s_type, 'Stony'], [:c_type, 'Carbonaceous'], [:o_type, 'Other']].freeze
  # The pie's diameter, and its labels' swatches, rows and leaders, in millimetres.
  PIE_DIAMETER = 20.0
  PIE_SEPARATOR_WIDTH = 0.35
  LABEL_SWATCH = 2.4
  LABEL_ROW_HEIGHT = 4.2
  LABEL_SIZE = 2.4
  # Between a swatch and its leader, and between a swatch and its text.
  SWATCH_GAP = 0.8
  SWATCH_TEXT_GAP = 1.2
  # How far a leader runs straight out from the pie, how far beyond the pie it bends to run level to its label, and how
  # much further the label is.
  LEADER_OUT = 1.5
  LEADER_ELBOW = 3.5
  LEADER_RUN = 2.0
  LEADER_WIDTH = 0.2
  LEADER_DOT = 0.4
  # Which side of the pie a label is on, as the sign of its x from the pie's centre.
  SIDE_RIGHT = 1
  SIDE_LEFT = -1
  # Where on a whole disc its one label points: due right, in degrees clockwise from the top.
  WHOLE_DISC_ANGLE = 90.0
  # How far each wedge's fill is mixed towards white, in the order of COMPOSITION; Other is grey, not the accent.
  PIE_ACCENT_TINTS = [0.0, 0.45, 0.8].freeze
  PIE_OTHER_TINT = 0.45
  private_constant :COMPOSITION, :PIE_DIAMETER, :PIE_SEPARATOR_WIDTH, :LABEL_SWATCH, :LABEL_ROW_HEIGHT, :LABEL_SIZE,
                   :SWATCH_GAP, :SWATCH_TEXT_GAP, :LEADER_OUT, :LEADER_ELBOW,
                   :LEADER_RUN, :LEADER_WIDTH, :LEADER_DOT, :SIDE_RIGHT,
                   :SIDE_LEFT, :WHOLE_DISC_ANGLE, :PIE_ACCENT_TINTS, :PIE_OTHER_TINT

  def compose_one_section(y, title, source)
    return compose_composition(y, title) if source == :composition
    return compose_section(y, title, uwp_cells(source)) if ALWAYS_SHOWN_SOURCES.include?(source)

    super
  end

  def section_shown?((_, source))
    return true if ALWAYS_SHOWN_SOURCES.include?(source)
    return composition_shares.any? || composition_cells.any? { |_, value| value.present? } if source == :composition

    super
  end

  # A section of the UWP's cells, or, if the belt has nothing for it, None with no label, as the heading says what it is.
  def uwp_cells(source)
    cells = send(source).select { |_, value, _| value.present? && value != BLANK }
    cells.presence || [[nil, NONE, grid_columns]]
  end

  # The composition as a labelled pie, then the resource rating. Returns the y below them,
  # or y itself if there is nothing to show.
  def compose_composition(y, title)
    return y unless section_shown?([title, :composition])

    top = compose_heading(y, title)
    top = compose_pie(top) + CELL_ROW_GAP if composition_shares.any?
    cells = composition_cells.select { |_, value, _| value.present? }
    (cells.any? ? compose_cells(top, cells) : top) + CELLS_SECTION_GAP
  end

  # [label, percentage, fill] for each type of planetoid the belt records a share for.
  def composition_shares
    @composition_shares ||= COMPOSITION.zip(pie_fills).filter_map do |(attribute, label), fill|
      share = @world.public_send(attribute)
      [label, share.to_f, fill] unless share.nil?
    end
  end

  def pie_fills
    accent = HandoutPalette.parse(@colours.fetch(:accent))
    white = HandoutPalette::WHITE
    PIE_ACCENT_TINTS.map { |tint| HandoutPalette.to_hex(HandoutPalette.mix(accent, white, tint)) } +
      [HandoutPalette.to_hex(HandoutPalette.mix(HandoutPalette.parse(@colours.fetch(:muted)), white, PIE_OTHER_TINT))]
  end

  # The pie, centred in the section, its wedges clockwise from the top in the order of COMPOSITION, each labelled with
  # its type and share on the side of the pie it faces, a leader running from the wedge's edge to the label. A type the
  # belt has none of has no wedge, so no label. The shares are drawn in proportion to their total, should they not
  # come to 100. Returns the y below it.
  def compose_pie(y)
    # Room above and below for the leaders that run straight out from the top and bottom of the pie.
    top = y + LEADER_OUT
    centre = [left + (frame_width / 2), top + (PIE_DIAMETER / 2)]
    wedges = pie_wedges(centre)
    @items.concat(wedges.map(&:first))
    wedges.group_by { |_, side, _| side }.each do |side, labelled|
      compose_pie_labels(centre, side, labelled, top)
    end
    top + PIE_DIAMETER + LEADER_OUT
  end

  # [wedge, side, [label, share]] for each type with a share, clockwise from the top.
  def pie_wedges(centre)
    total = composition_shares.sum { |_, share, _| share }
    return [] unless total.positive?

    start = 0.0
    composition_shares.filter_map do |label, share, fill|
      next if share <= 0

      sweep = HandoutCanvas::FULL_CIRCLE * share / total
      wedge = HandoutCanvas::Wedge.new(x: centre.first, y: centre.last, radius: PIE_DIAMETER / 2, start: start,
                                       sweep: sweep, fill: fill, stroke: '#ffffff', stroke_width: PIE_SEPARATOR_WIDTH)
      start += sweep
      [wedge, pie_side(wedge), [label, share]]
    end
  end

  # The angle a wedge's label points at: the middle of its arc, or due right for a whole disc.
  def label_angle(wedge) = wedge.full_circle? ? WHOLE_DISC_ANGLE : wedge.start + (wedge.sweep / 2)

  def pie_side(wedge) = label_angle(wedge) < HandoutCanvas::FULL_CIRCLE / 2 ? SIDE_RIGHT : SIDE_LEFT

  # The point at `distance` from the centre at `degrees` clockwise from the top.
  def pie_point(centre, degrees, distance)
    radians = (degrees - 90) * Math::PI / 180
    [centre.first + (distance * Math.cos(radians)), centre.last + (distance * Math.sin(radians))]
  end

  # The labels on one side, each level with the edge of its wedge where there is room, otherwise moved just clear of
  # the one above, and the lot moved up should that take them below the pie.
  def compose_pie_labels(centre, side, labelled, top)
    angles = labelled.map { |wedge, _, _| label_angle(wedge) }
    rows = label_rows(angles.map { |angle| pie_point(centre, angle, (PIE_DIAMETER / 2) + LEADER_OUT).last }, top)
    labelled.zip(angles, rows).each do |(wedge, _, (label, share)), angle, row_y|
      compose_pie_label(centre, side, wedge.fill, angle, row_y, "#{label} #{whole(share)}%")
    end
  end

  # The y of each label's middle, in the order given: as near its wedge as it can be with no two closer than a row.
  def label_rows(wanted, top)
    order = wanted.each_index.sort_by { |index| wanted[index] }
    floor = top + (LABEL_ROW_HEIGHT / 2)
    placed = {}
    order.each do |index|
      placed[index] = [wanted[index], floor].max
      floor = placed[index] + LABEL_ROW_HEIGHT
    end
    overrun = [placed.values.max - (top + PIE_DIAMETER - (LABEL_ROW_HEIGHT / 2)), 0].max
    wanted.each_index.map { |index| placed[index] - overrun }
  end

  # A dot on the wedge's edge at `angle`, a leader straight out from it, then across to the label and level into it, then the label's swatch and text,
  # reading away from the pie.
  def compose_pie_label(centre, side, fill, angle, row_y, label)
    anchor = pie_point(centre, angle, PIE_DIAMETER / 2)
    out = pie_point(centre, angle, (PIE_DIAMETER / 2) + LEADER_OUT)
    elbow_x = centre.first + (side * ((PIE_DIAMETER / 2) + LEADER_ELBOW))
    elbow_x = side == SIDE_RIGHT ? [elbow_x, out.first].max : [elbow_x, out.first].min
    end_x = elbow_x + (side * LEADER_RUN)
    @items << HandoutCanvas::Wedge.new(x: anchor.first, y: anchor.last, radius: LEADER_DOT,
                                       start: 0.0, sweep: HandoutCanvas::FULL_CIRCLE, fill: colour_for(:ink))
    @items << HandoutCanvas::Polyline.new(points: [anchor, out, [elbow_x, row_y], [end_x, row_y]],
                                          stroke: colour_for(:ink), stroke_width: LEADER_WIDTH)
    swatch_x = side == SIDE_RIGHT ? end_x + SWATCH_GAP : end_x - SWATCH_GAP - LABEL_SWATCH
    @items << rect(swatch_x, row_y - (LABEL_SWATCH / 2), LABEL_SWATCH, LABEL_SWATCH, fill: fill)
    baseline = row_y + (LABEL_SIZE * BASELINE_RATIO)
    if side == SIDE_RIGHT
      @items << text(swatch_x + LABEL_SWATCH + SWATCH_TEXT_GAP, baseline, label, size: LABEL_SIZE)
    else
      @items << text(swatch_x - SWATCH_TEXT_GAP, baseline, label, size: LABEL_SIZE, anchor: 'end')
    end
  end

  # The resource rating, by what it means rather than its number, as the form is for players.
  def composition_cells
    [['Resources', helpers.resource_rating_description(@world.resource_rating), grid_columns]]
  end

  # How many planetoids there are in all, of size 1 or larger, and of size S, and of size 0 if the belt has any.
  def planetoid_count_cells
    size_count_cells('Total planetoids', planetoid_rows.planetoids.size, planetoid_rows.size_counts)
  end

  # When the table has room for only some of the planetoids, the largest are the ones it lists.
  def capped_rows(rows, capacity)
    return rows if rows.size <= capacity

    planetoid_rows.largest(capacity - 1) + [yield(rows.size - (capacity - 1))]
  end

  # The planetoids: their counts on the heading line, over the table of them, as for a world's moons.
  def compose_subordinates(y)
    compose_counted_table(y, 'Major bodies', planetoid_count_cells, BODY_COLUMNS, planetoid_rows.rows,
                          BODY_TEXT_COLUMNS, BODY_ROW_HEIGHT) do |hidden|
      SurveyPlanetoidRows::Row.new(object: "+ #{hidden} more")
    end
  end
end
