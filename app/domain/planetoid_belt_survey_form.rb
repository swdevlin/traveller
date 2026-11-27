# frozen_string_literal: true

# Composes the IISS Class IV Part P.B Survey form (form 0407K-IV PART P.B, from the World Builder's Handbook), the
# detailed physical survey of a planetoid belt, as a page of HandoutCanvas primitives for star_systems/handout.svg.erb
# to draw and SvgPdf to turn into a PDF.
#
# It is laid out like the world survey (see WorldSurveyForm), which it extends, with a section for each part of the
# Handbook's form: orbit, composition, the planetoids (how many there are in all, of size 1 or larger, and of size S) and resources,
# then a table of the planetoids recorded for the belt, in order of their distance from the star. If the table has room
# for only some of them, the largest sizes are listed first and the last row counts the rest. A belt has no map. Like the other handouts it
# is for the players, so the port briefing holds the belt's player notes, never its referee notes.
class PlanetoidBeltSurveyForm < WorldSurveyForm
  TITLE = 'IISS CLASS IV SURVEY'
  FORM_NUMBER = 'FORM 0407K-IV PART P.B'

  BODY_COLUMNS = [
    [:object, 'Object', 3.0], [:sah, 'SAH/UWP', 3.0], [:orbit, 'Orbit#', 2.0], [:au, 'AU', 2.2],
    [:eccentricity, 'Ecc', 1.8], [:period, 'Period', 2.8], [:diameter, 'Diameter', 2.2], [:density, 'Density', 2.0],
    [:mass, 'Mass', 2.4]
  ].freeze
  BODY_TEXT_COLUMNS = %i[object sah period].freeze
  BODY_ROW_HEIGHT = 5.0
  # The sizes below 1, which are counted separately from the larger ones.
  SMALLER_SIZES = %w[0 S].freeze

  def filename
    "#{world_name.parameterize}-class-iv-belt-survey.pdf"
  end

  private

  def form_number = FORM_NUMBER

  SECTION_PAIRS = [
    [['Orbit', :orbit_cells], ['Jump shadow', :jump_shadow]],
    [['Composition', :composition_cells], ['Planetoids', :count_cells]],
    [['Resources', :resource_cells]]
  ].freeze
  private_constant :SECTION_PAIRS

  # No column beside a moon diagram: all the sections are in pairs.
  def column_sections = []
  def section_pairs = SECTION_PAIRS

  # A belt has no map.
  def map_image = nil

  def planetoid_rows = @planetoid_rows ||= SurveyPlanetoidRows.new(@world)

  def orbit_cells
    [['Orbit#', decimal(@world.orbit)], ['Average AU', decimal(@world.au, 3)], ['Span (orbits)', decimal(@world.span)],
     ['Average period', period(@world.period)], ['HZCO deviation', decimal(@world.effective_hzco_deviation)]]
  end

  def composition_cells
    [['m-type (%)', @world.m_type&.to_s], ['s-type (%)', @world.s_type&.to_s], ['c-type (%)', @world.c_type&.to_s],
     ['Other (%)', @world.o_type&.to_s], ['Bulk', @world.bulk&.to_s]]
  end

  # How many planetoids there are in all, of size 1 or larger, and of size S, and of size 0 if the belt has any.
  def count_cells
    counts = planetoid_rows.size_counts
    larger = counts.reject { |size, _| SMALLER_SIZES.include?(size) }.values.sum
    cells = [['Total planetoids', planetoid_rows.planetoids.size.to_s], ['Size 1+', larger.to_s],
             ['Size S', counts.fetch('S', 0).to_s]]
    cells << ['Size 0', counts['0'].to_s] if counts['0']
    cells
  end

  def resource_cells
    rating = @world.resource_rating
    [['Rating', (rating && "#{rating} — #{helpers.resource_rating_description(rating)}"), 4]]
  end

  # When the table has room for only some of the planetoids, the largest are the ones it lists.
  def capped_rows(rows, capacity)
    return rows if rows.size <= capacity

    planetoid_rows.largest(capacity - 1) + [yield(rows.size - (capacity - 1))]
  end

  def compose_subordinates(y)
    compose_row_table(y, 'Major bodies', BODY_COLUMNS, planetoid_rows.rows, BODY_TEXT_COLUMNS, BODY_ROW_HEIGHT) do |hidden|
      SurveyPlanetoidRows::Row.new(object: "+ #{hidden} more")
    end
  end
end
