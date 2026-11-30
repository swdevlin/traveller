# frozen_string_literal: true

# Composes the IISS Class IV Part P.B Survey form (form 0407K-IV PART P.B, from the World Builder's Handbook), the
# detailed physical survey of a planetoid belt, as a page of HandoutCanvas primitives for star_systems/handout.svg.erb
# to draw and SvgPdf to turn into a PDF.
#
# It is laid out like the world survey (see WorldSurveyForm), which it extends: the orbit (led by the star) beside the
# composition, bulk and resource rating, then the jump shadow beside a table of its major cities, if it has any (as on
# the world survey), then a table of the planetoids recorded for the belt, in
# order of their distance from the star, with their counts (in all, of size 1 or larger, and of size S) on the heading
# line, as for a world's moons. If the table has room for only some of them, the largest sizes are listed first and the
# last row counts the rest. A belt has no map. Like the other handouts it
# is for the players, so the port briefing holds the belt's player notes, never its referee notes.
class PlanetoidBeltSurveyForm < WorldSurveyForm
  TITLE = 'IISS CLASS IV SURVEY'
  FORM_NUMBER = 'FORM 0407K-IV PART P.B'

  # In the same order, and with the same units, as the moons table on the world survey. No orbit number: the AU says
  # where each planetoid is.
  BODY_COLUMNS = [
    [:object, 'Object', 3.0], [:sah, 'SAH/UWP', 3.0], [:au, 'AU', 2.2],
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

  # The major cities, if the belt has any, are beside the jump shadow.
  SECTIONS = [['Orbit', :orbit_cells], ['Composition', :composition_cells], ['Jump shadow', :jump_shadow],
              ['Major cities', :cities]].freeze
  private_constant :SECTIONS

  # No column beside a moon diagram: all the sections are in pairs.
  def column_sections = []
  def sections = SECTIONS

  # A belt has no map.
  def map_image = nil

  def planetoid_rows = @planetoid_rows ||= SurveyPlanetoidRows.new(@world)

  # The orbit, led by the star it is around.
  def orbit_cells
    [['Star', primary_star_text, 2], ['Orbit#', decimal(@world.orbit)], ['Average AU', decimal(@world.au, 3)],
     ['Span (orbits)', decimal(@world.span)], ['Average period', period(@world.period)],
     ['HZCO deviation', decimal(@world.effective_hzco_deviation)]]
  end

  # What the belt is made of, its bulk and its resource rating.
  def composition_cells
    rating = @world.resource_rating
    [['m-type (%)', @world.m_type&.to_s], ['s-type (%)', @world.s_type&.to_s], ['c-type (%)', @world.c_type&.to_s],
     ['Other (%)', @world.o_type&.to_s], ['Bulk', @world.bulk&.to_s],
     ['Resources', (rating && "#{rating} — #{helpers.resource_rating_description(rating)}"), 2]]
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
