# frozen_string_literal: true

# The page layout shared by the IISS survey forms (StarSystemSurveyForm, StarSystemClassIiSurveyForm and
# WorldSurveyForm), which are laid out like the system overview rather than as the Handbook's blank forms to write
# in: a title block, a strip of headline figures, then sections under accent headings in the viewer's theme.
#
# A form includes this and supplies:
#   title, form_number  the form's name and number, for the title block
#   heading_name        the large name under them
#   location_line       the muted line under that
#   fields              [[label, value]] for the headline strip; a blank value is a space to write in
#   comments_text       the player notes, in markdown, for the port briefing, if any
# and sets @campaign, @width, @height and (with colours_for) @colours before composing @items.
module SurveyFormLayout
  extend ActiveSupport::Concern

  PAPER_SIZES = StarSystemHandout::PAPER_SIZES

  # The fixed colours; the accent and its tints come from the viewer's theme (HandoutPalette).
  BASE_COLOURS = StarSystemHandout::BASE_COLOURS
  MARKDOWN_FILLS = { code: :code, box: :tint, quote: :muted, rule: :rule }.freeze

  FOOTER_LEFT = 'IMPERIAL INTERSTELLAR SCOUT SERVICE'
  FOOTER_DATES = ['INITIAL SURVEY', 'LAST UPDATED'].freeze
  FOOTER_SIZE = 1.6
  FOOTER_SPACING = 0.25
  FOOTER_GAP = 2.0
  FOOTER_SECTION_GAP = 8.0
  # How wide the space to write each date in is, and how far below the footer's text it is ruled, in millimetres.
  FOOTER_DATE_WIDTH = 24.0
  FOOTER_RULE_DROP = 0.5
  MARGIN = 10.0
  EYEBROW_SIZE = 2.0
  HEADER_HEIGHT = 21.0
  FOOTER_HEIGHT = 7.0
  HEADING_HEIGHT = 5.5
  SECTION_GAP = 4.0
  RULE_WIDTH = 0.25
  ROW_RULE_WIDTH = 0.15
  TABLE_ROW_HEIGHT = 5.6
  FIELD_LABEL_SIZE = 1.8
  FIELD_VALUE_SIZE = 2.8
  FIELDS_HEIGHT = 11.0
  LABEL_SIZE = 1.8
  VALUE_SIZE = 2.6
  CELL_PADDING = 1.5
  COMMENTS_SIZE = 2.4
  COMMENTS_MIN_SIZE = 1.8
  # Periods mix days and years, so they are left alone rather than lined up.
  TEXT_COLUMNS = %i[component classification period].freeze
  # Eccentricities are all less than one, so they are set flush right: lined up on the decimal point, a single small one
  # (0.0009) would push the rest away from their heading.
  RIGHT_COLUMNS = %i[eccentricity].freeze
  # The table's type is shrunk, at the most to this, to fit long entries.
  TABLE_MIN_SIZE = 1.5
  # Type in a table row is at most this fraction of the row's height.
  ROW_TEXT_RATIO = 0.46
  # The baseline sits this far below the middle of a line of text of a given size.
  BASELINE_RATIO = 0.35
  # The gap between a number and its unit in a table, in characters.
  UNIT_GAP = 0.5

  private

  def colours_for(theme)
    BASE_COLOURS.merge(HandoutPalette.for(theme))
  end

  # [height, width]: the paper sizes are landscape, so a form's page is the same size turned on its side.
  def portrait_size(campaign)
    PAPER_SIZES.fetch(campaign.handout_paper_size_or_default) { PAPER_SIZES.fetch('letter') }
  end

  def content_width = @width - (2 * MARGIN)

  # Sections and tables are drawn within a frame: the page's width by default, or a column of it (see within_column).
  def left = @frame ? @frame[:x] : MARGIN
  def frame_width = @frame ? @frame[:width] : content_width

  def within_column(x, width)
    previous = @frame
    @frame = { x: x, width: width }
    yield
  ensure
    @frame = previous
  end

  # The y the page's content must stay above.
  def bottom = @height - MARGIN - FOOTER_HEIGHT

  def compose_header(top)
    right = @width - MARGIN
    name = heading_name.upcase
    name_size = [8.5, (content_width * 0.5) / (name.length * 0.85)].min

    @items << text(MARGIN, top + 2.4, "#{@campaign.name} // #{title}".upcase, size: EYEBROW_SIZE, fill: :accent,
                                                                                spacing: 0.3)
    @items << text(MARGIN, top + 12.0, name, size: name_size, font: :display, weight: 'bold')
    @items << text(MARGIN, top + 17.5, location_line, size: 2.4, fill: :muted)
    @items << text(right, top + 17.5, allegiance_name, size: 2.4, fill: :muted, anchor: 'end') if allegiance_name
    @items << rect(MARGIN, top + HEADER_HEIGHT - 1.0, content_width, 0.7, fill: :accent)
    top + HEADER_HEIGHT + 2.0
  end

  # The allegiance at the right of the location line, as on the system overview. One the players do not know of is
  # left off, since the form is for them.
  def allegiance_name
    allegiance.name if allegiance&.known?
  end

  def allegiance = @system&.allegiance

  # The headline figures in a strip of small labelled values, a label above its value. A blank value is a space to
  # write in, so it is ruled.
  def compose_fields(y)
    return y if fields.empty?

    cell_width = content_width / fields.size
    fields.each_with_index do |(label, value), index|
      x = MARGIN + (index * cell_width)
      @items << text(x, y + FIELD_LABEL_SIZE, label.upcase, size: FIELD_LABEL_SIZE, fill: :muted, spacing: 0.15)
      @items << text(x, y + 3.4 + FIELD_VALUE_SIZE, value, size: FIELD_VALUE_SIZE)
    end
    y + FIELDS_HEIGHT + SECTION_GAP
  end

  # An accent heading over a thin rule, as on the system overview. Returns the y below it.
  def compose_heading(y, title)
    @items << text(left, y + 2.4, title.upcase, size: EYEBROW_SIZE, fill: :accent, weight: 'bold', spacing: 0.3)
    @items << rect(left, y + 3.6, frame_width, RULE_WIDTH, fill: :rule)
    y + HEADING_HEIGHT
  end

  # A heading row of small muted labels, then a row for every entry with a hairline under it. Returns the y below it.
  # The type is set no larger than the row height allows, and smaller if the entries do not fit across the table.
  def compose_table(y, columns, rows, row_height: TABLE_ROW_HEIGHT, text_columns: TEXT_COLUMNS, fit_columns: [])
    table = { columns: columns, text_columns: text_columns, fit_columns: fit_columns, row_height: row_height }
    widths, size = column_widths(table, rows, [VALUE_SIZE, row_height * ROW_TEXT_RATIO].min)

    compose_headings(table, widths, size, y)
    (rows.size + 1).times do |index|
      @items << rect(left, y + (row_height * (index + 1)) - ROW_RULE_WIDTH, frame_width, ROW_RULE_WIDTH,
                     fill: index.zero? ? :muted : :rule)
    end

    compose_values(table, rows, widths, size, y + row_height)
    y + (row_height * (rows.size + 1))
  end

  # Headings sit over their values: at the left for text, and at the right for the numbers lined up under them.
  def compose_headings(table, widths, size, top)
    x = left
    baseline = top + (table[:row_height] / 2.0) + (size * BASELINE_RATIO)
    table[:columns].zip(widths).each do |(key, heading, _), column_width|
      options = { size: [LABEL_SIZE, size].min, fill: :muted }
      if table[:text_columns].include?(key)
        @items << text(x + CELL_PADDING, baseline, heading.upcase, **options)
      else
        @items << text(x + column_width - CELL_PADDING, baseline, heading.upcase, anchor: 'end', **options)
      end
      x += column_width
    end
  end

  # Text columns start at the left of the cell. Numbers are lined up on their decimal point (or on their last digit
  # when they have none), with the column's longest trailing part (the decimals and any unit) ending at the right.
  # Numbers with units (see compose_with_unit) and eccentricities are set flush right. A fit column is text that is
  # shrunk, if it must be, to stay inside its cell.
  def compose_values(table, rows, widths, size, top)
    x = left
    table[:columns].zip(widths).each do |(key, _, _), column_width|
      values = rows.map { |line| line.public_send(key).to_s }
      alignment = table[:text_columns].include?(key) ? nil : decimal_alignment(values)
      unit_length = unit_length(values) if alignment
      values.each_with_index do |value, index|
        next if value.empty?

        value_size = table[:fit_columns].include?(key) ? fitted_size(value, column_width, size) : size
        baseline = top + (table[:row_height] * index) + (table[:row_height] / 2.0) + (value_size * BASELINE_RATIO)
        right_edge = x + column_width - CELL_PADDING
        if unit_length&.positive?
          compose_with_unit(right_edge, baseline, value, unit_length, value_size)
        elsif RIGHT_COLUMNS.include?(key)
          @items << text(right_edge, baseline, value, size: value_size, anchor: 'end')
        else
          @items << text(value_x(value, x, column_width, alignment, size), baseline, value, size: value_size)
        end
      end
      x += column_width
    end
  end

  # The longest unit after a space ("16.8 d") in a column of numbers; zero when none has a unit.
  def unit_length(values)
    values.map { |value| value.split(' ', 2)[1].to_s.length }.max.to_i
  end

  # In a column of numbers with units the units are lined up at the left of a strip at the right of the cell, as wide
  # as the longest of them, and the numbers are set flush right only half a space before it.
  def compose_with_unit(right_edge, baseline, value, unit_length, size)
    number, unit = value.split(' ', 2)
    unit_x = right_edge - (unit_length * char_width(size))
    @items << text(unit_x - (UNIT_GAP * char_width(size)), baseline, number, size: size, anchor: 'end')
    @items << text(unit_x, baseline, unit, size: size) if unit
  end

  def fitted_size(value, column_width, size)
    [size, (column_width - (2 * CELL_PADDING)) / (value.length * SvgMarkdownLayout::CHAR_RATIO)].min
  end

  # How many characters follow the decimal point (including it and any unit) in the column's longest value.
  def decimal_alignment(values)
    values.map { |value| split_decimal(value).last.length }.max.to_i
  end

  def value_x(value, column_left, column_width, tail_length, size)
    return column_left + CELL_PADDING unless tail_length

    whole = split_decimal(value).first
    right_edge = column_left + column_width - CELL_PADDING
    right_edge - ((tail_length + whole.length) * char_width(size))
  end

  # "0.039y" => ["0", ".039y"]; "91 d" => ["91", " d"]; "5,440" => ["5,440", ""]; "—" => ["—", ""]
  def split_decimal(value)
    value.match(/\A([^.\s]*)(.*)\z/).captures
  end

  def char_width(size) = size * SvgMarkdownLayout::CHAR_RATIO

  # Column widths for a table, and the type size it is set in. Widths follow the columns' weights, but no column is
  # narrower than its longest entry. If the entries do not all fit at the largest size the type is made smaller.
  def column_widths(table, rows, largest_size)
    weights = table[:columns].map { |_, _, weight| weight }
    sizes = largest_size.step([TABLE_MIN_SIZE, largest_size].min, -0.1).to_a
    size = sizes.find { |candidate| minimum_widths(table, rows, candidate).sum <= frame_width } || sizes.last
    minimum = minimum_widths(table, rows, size)
    spare = [frame_width - minimum.sum, 0].max
    [minimum.zip(weights).map { |least, weight| least + (spare * weight / weights.sum) }, size]
  end

  def minimum_widths(table, rows, size)
    table[:columns].map do |key, heading, _|
      values = rows.map { |line| line.public_send(key).to_s }
      characters = characters_needed(table, key, values)
      [heading.length * char_width([LABEL_SIZE, size].min), characters * char_width(size)].max + (2 * CELL_PADDING)
    end
  end

  # A fit column needs no more than its heading, since its text shrinks to suit.
  def characters_needed(table, key, values)
    return 0 if table[:fit_columns].include?(key)

    table[:text_columns].include?(key) ? values.map(&:length).max.to_i : aligned_length(values)
  end

  # The characters a column of decimal-aligned numbers needs: the longest whole part and the longest tail.
  def aligned_length(values)
    parts = values.map { |value| split_decimal(value) }
    parts.map { |whole, _| whole.length }.max.to_i + parts.map { |_, tail| tail.length }.max.to_i
  end

  # The port briefing (the player notes), set in markdown under a heading, as large as will fit the room left. Without notes there is
  # nothing to show, so there is no heading.
  # The room the port briefing needs at full size: nothing without notes, else its heading and the text.
  def comments_height
    notes = comments_text.to_s.strip
    return 0.0 if notes.empty?

    @comments_height ||= HEADING_HEIGHT + SvgMarkdownLayout.fit(notes, width: frame_width, max_height: bottom,
                                                                       size: COMMENTS_SIZE,
                                                                       min_size: COMMENTS_MIN_SIZE).height
  end

  def compose_comments(y)
    notes = comments_text.to_s.strip
    return if notes.empty?

    top = compose_heading(y, StarSystemHandout::PLAYER_NOTES_TITLE)
    layout = SvgMarkdownLayout.fit(notes, width: frame_width, max_height: bottom - top, size: COMMENTS_SIZE,
                                          min_size: COMMENTS_MIN_SIZE)
    markdown_items(layout, left, top)
  end

  def markdown_items(layout, left, top)
    layout.rects.each do |r|
      @items << rect(left + r.x, top + r.y, r.width, r.height, fill: MARKDOWN_FILLS.fetch(r.kind))
    end
    layout.texts.each do |t|
      @items << text(left + t.x, top + t.y, t.text, size: t.size, weight: t.style[:bold] ? 'bold' : nil,
                                                    italic: t.style[:italic], strike: t.style[:strike],
                                                    underline: t.style[:underline])
    end
  end

  # The footer: the service's name at the left, then the survey dates, left blank to be written in, and the form's
  # number at the right.
  def compose_footer
    base = @height - MARGIN - FOOTER_RULE_DROP - ROW_RULE_WIDTH
    @items << rect(MARGIN, base - 4.0, content_width, RULE_WIDTH, fill: :rule)
    @items << text(MARGIN, base, FOOTER_LEFT, size: FOOTER_SIZE, fill: :muted, spacing: FOOTER_SPACING)
    x = MARGIN + footer_text_width(FOOTER_LEFT) + FOOTER_SECTION_GAP
    FOOTER_DATES.each do |label|
      @items << text(x, base, label, size: FOOTER_SIZE, fill: :muted, spacing: FOOTER_SPACING)
      x += footer_text_width(label) + FOOTER_GAP
      @items << rect(x, base + FOOTER_RULE_DROP, FOOTER_DATE_WIDTH, ROW_RULE_WIDTH, fill: :muted)
      x += FOOTER_DATE_WIDTH + FOOTER_GAP + FOOTER_GAP
    end
    right = @width - MARGIN
    @items << text(right, base, form_number, size: FOOTER_SIZE, fill: :muted, anchor: 'end', spacing: FOOTER_SPACING)
  end

  def footer_text_width(label) = label.length * ((FOOTER_SIZE * SvgMarkdownLayout::CHAR_RATIO) + FOOTER_SPACING)

  def text(x, y, string, size: VALUE_SIZE, font: :mono, fill: :ink, weight: nil, italic: false, strike: false,
           underline: false, anchor: 'start', spacing: nil)
    HandoutCanvas::Text.new(x: x, y: y, size: size, text: string.to_s, font: font, fill: colour_for(fill),
                            weight: weight, italic: italic, strike: strike, underline: underline, anchor: anchor,
                            spacing: spacing)
  end

  def rect(x, y, rect_width, rect_height, fill:)
    HandoutCanvas::Rect.new(x: x, y: y, width: rect_width, height: rect_height, fill: colour_for(fill))
  end

  # A theme colour name, or a hex colour used as it is.
  def colour_for(colour)
    colour.is_a?(String) ? colour : @colours.fetch(colour)
  end
end
