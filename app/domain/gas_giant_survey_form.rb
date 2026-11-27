# frozen_string_literal: true

# Composes the Class IV survey of a gas giant as a page of HandoutCanvas primitives for star_systems/handout.svg.erb to
# draw and SvgPdf to turn into a PDF. The World Builder's Handbook has no form of its own for a gas giant, so this
# adapts its Class IV Part P world form (form 0407F-IV PART P; see WorldSurveyForm, which it extends): size, orbit,
# rotation and jump shadow, with a diagram of the orbits of all the moons, then the moons: a count of them over a table.
# It is Part G of the Class IV form (P for a planet, G for a gas giant). A gas giant has no surface, so there are no
# atmosphere, hydrographics, life or resource sections and no map.
#
# The moons are listed in order of their distance from the gas giant. If the table has room for only some of them, the
# largest sizes are listed first (and, within a size, the nearest), as for a belt's planetoids, and the last row counts
# the rest. Like the other handouts it is for the players, so the port briefing holds the gas giant's player notes,
# never its referee notes.
class GasGiantSurveyForm < WorldSurveyForm
  TITLE = 'IISS CLASS IV SURVEY · GAS GIANT'
  FORM_NUMBER = 'FORM 0407F-IV PART G'

  def filename
    "#{world_name.parameterize}-class-iv-gas-giant-survey.pdf"
  end

  private

  def title = TITLE
  def form_number = FORM_NUMBER

  COLUMN_SECTIONS = [['Size', :giant_size_cells], ['Orbit', :orbit_cells], ['Rotation', :rotation_cells],
                     ['Jump shadow', :jump_shadow]].freeze
  private_constant :COLUMN_SECTIONS

  def column_sections = COLUMN_SECTIONS

  # Nothing below the column: a gas giant has no surface.
  def section_pairs = []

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
end
