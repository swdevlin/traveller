# frozen_string_literal: true

# Composes the IISS Class 0/I Survey form (form 0421B-0I, from the World Builder's Handbook) for a star system as a
# list of HandoutCanvas primitives, for star_systems/handout.svg.erb to draw and SvgPdf to turn into a PDF.
#
# The form is filled in by the app, so it is laid out like the system overview rather than as the Handbook's blank
# of boxes to write in: a title block, a strip of the system's headline figures, then a table with a row for every
# star (see SurveyStarRows) under an accent heading, in the viewer's theme. Like the other handouts it is for the
# players, so the port briefing holds the system's player notes, never its referee notes. The survey dates are left
# blank to be written in.
# Numbers are set right-aligned on their decimal points, except periods, which are left-aligned.
class StarSystemSurveyForm
  include SurveyFormLayout

  TITLE = 'IISS CLASS 0/I SURVEY'
  FORM_NUMBER = 'FORM 0421B-0I'
  # The form is printed with these two filled in as in the Handbook's own example.
  PLANETARY_DETECTIONS = 'n/a'
  CLASS_I_STATUS = 'No'

  COLUMNS = [
    [:component, 'Component', 3.0], [:classification, 'Class', 3.0], [:mass, 'Mass', 2.2],
    [:temperature, 'Temp', 2.2], [:diameter, 'Diameter', 2.6], [:luminosity, 'Luminosity', 3.0],
    [:orbit, 'Orbit', 2.0], [:au, 'AU', 2.0], [:eccentricity, 'Ecc', 1.8], [:period, 'Period', 2.8],
    [:hzco, 'HZCO', 2.0]
  ].freeze

  attr_reader :width, :height

  def initialize(star_system, campaign, theme: nil)
    @system = star_system
    @campaign = campaign
    @height, @width = portrait_size(campaign)
    @colours = colours_for(theme)
    @star_rows = star_rows
  end

  def items
    @items ||= compose
  end

  def filename
    "#{@system.display_name.parameterize}-class-0-i-survey.pdf"
  end

  private

  # What differs between the forms: the title block, the headline figures, and the star table's columns and rows.
  def title = TITLE
  def form_number = FORM_NUMBER
  def columns = COLUMNS
  def star_rows = SurveyStarRows.new(@system)

  def fields
    [['System Age (Gyr)', age_text], ['Stellar', @star_rows.star_count.to_s],
     ['Planetary Detections', PLANETARY_DETECTIONS],
     ['Class I Status', CLASS_I_STATUS]]
  end

  def compose
    @items = []
    y = compose_header(MARGIN)
    y = compose_fields(y)
    y = compose_stars(y)
    compose_body(y)
    compose_footer
    @items
  end

  # What follows the stars. The Class II/III form adds its objects table before the comments.
  def compose_body(y)
    compose_comments(y)
  end

  def heading_name = @system.display_name
  def comments_text = @system.player_notes

  def location_line
    parsec = @system.parsec
    [
      parsec.sector.name,
      parsec.hex_code,
      parsec.subsector&.name&.then { |name| "#{name} subsector" }
    ].compact_blank.join(' · ')
  end

  def age_text
    @age_text ||= begin
      age = @system.age
      age.blank? ? SurveyFormatting::BLANK : ApplicationController.helpers.format_precision(age, precision: 1)
    end
  end

  def compose_stars(y)
    y = compose_heading(y, 'Stars')
    compose_table(y, columns, @star_rows.rows) + SECTION_GAP
  end
end
