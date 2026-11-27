# frozen_string_literal: true

# Composes the system survey handout, the replacement for the IISS Class II/III Survey form (form 0421D-II.III, from
# the World Builder's Handbook), as a page of HandoutCanvas primitives for star_systems/handout.svg.erb to draw and
# SvgPdf to turn into a PDF.
#
# It carries the Class II/III form's data, but is a landscape page like the system overview: the title block and
# headline figures (the counts of each kind of world), the system's schematic map across the top, then two columns.
# On the left are the stars, with the MAO column the Class 0/I form lacks (see SurveyStarRows) and, below them, the
# system's player notes, since it is a handout for the players; on the right is a row for every world in the system
# (see SurveyObjectRows). A long list of objects
# makes the rows shorter, down to a limit, and any that still do not fit are counted in the last row.
class StarSystemClassIiSurveyForm < StarSystemSurveyForm
  include SurveyFormSchematic

  TITLE = 'IISS CLASS II/III SURVEY'
  FORM_NUMBER = 'FORM 0421D-II.III'
  CLASS_III_STATUS = 'No'

  COLUMNS = [
    [:component, 'Component', 3.0], [:classification, 'Class', 3.0], [:mass, 'Mass', 2.2],
    [:temperature, 'Temp', 2.2], [:diameter, 'Diameter', 2.6], [:luminosity, 'Luminosity', 3.0],
    [:orbit, 'Orbit#', 2.0], [:au, 'AU', 2.0], [:eccentricity, 'Ecc', 1.8], [:period, 'Period', 2.8],
    [:mao, 'MAO', 2.0], [:hzco, 'HZCO', 2.0]
  ].freeze

  OBJECT_COLUMNS = [
    [:primary, 'Primary', 2.6], [:object, 'Object', 3.0], [:orbit, 'Orbit#', 2.2], [:au, 'AU', 2.2],
    [:eccentricity, 'Ecc', 1.8], [:period, 'Period', 2.8], [:sah, 'SAH/UWP', 3.2], [:sub, 'Sub', 1.6],
    [:notes, 'Notes', 8.0]
  ].freeze
  OBJECT_TEXT_COLUMNS = %i[primary object period sah sub notes].freeze
  OBJECT_FIT_COLUMNS = %i[notes].freeze

  OBJECT_ROW_HEIGHT = 5.0
  OBJECT_MIN_ROW_HEIGHT = 2.6
  COLUMN_GAP = 6.0
  # Room kept below the stars for the comments when working out how tall the schematic can be.
  COMMENTS_ALLOWANCE = 30.0

  def initialize(star_system, campaign, theme: nil, moons: nil)
    super(star_system, campaign, theme: theme)
    @moons = moons
    # A landscape page: the paper sizes are landscape already.
    @width, @height = @height, @width
  end

  def filename
    "#{@system.display_name.parameterize}-class-ii-iii-survey.pdf"
  end

  private

  def title = TITLE
  def form_number = FORM_NUMBER
  def columns = COLUMNS
  def star_rows = SurveyStarRows.new(@system, pair_zone_on_composite: true)

  def fields
    [['System Age (Gyr)', age_text], ['Stellar', @star_rows.star_count.to_s],
     ['Gas Giants', @system.gas_giant_count.to_i.to_s], ['Planetoid Belts', @system.belt_count.to_i.to_s],
     ['Terrestrials', @system.terrestrial_count.to_i.to_s], ['Class III Status', CLASS_III_STATUS]]
  end

  def object_rows = @object_rows ||= SurveyObjectRows.new(@system).rows

  def compose
    @items = []
    y = compose_header(MARGIN)
    y = compose_fields(y)
    y = schematic(y)
    compose_columns(y)
    compose_footer
    @items
  end

  # ---- schematic -----------------------------------------------------------------------------

  def schematic(top)
    tables = [@star_rows.rows.size + 1, object_rows.size + 1].max * OBJECT_ROW_HEIGHT
    tables += COMMENTS_ALLOWANCE if comments_text.present?
    compose_schematic(top, StarSystemMapLayout.new(@system, moons: @moons), tables)
  end

  # ---- tables --------------------------------------------------------------------------------

  def compose_columns(top)
    column_width = (content_width - COLUMN_GAP) / 2
    within_column(MARGIN, column_width) { compose_stars_column(top) }
    within_column(MARGIN + column_width + COLUMN_GAP, column_width) { compose_objects(top) }
  end

  def compose_stars_column(top)
    compose_comments(compose_stars(top))
  end

  def compose_objects(top)
    top = compose_heading(top, 'Objects')
    available = bottom - top
    rows = shown_objects((available / OBJECT_MIN_ROW_HEIGHT).floor - 1)
    row_height = [OBJECT_ROW_HEIGHT, available / (rows.size + 1)].min

    compose_table(top, OBJECT_COLUMNS, rows, row_height: row_height, text_columns: OBJECT_TEXT_COLUMNS,
                                             fit_columns: OBJECT_FIT_COLUMNS)
  end

  # All the objects that fit in `capacity` rows. If there are too many, the last row says how many are left out.
  def shown_objects(capacity)
    return object_rows if object_rows.size <= capacity

    hidden = object_rows.size - (capacity - 1)
    object_rows.first(capacity - 1) + [SurveyObjectRows::Row.new(notes: "#{hidden} more objects not shown")]
  end
end
