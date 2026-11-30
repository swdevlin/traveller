# frozen_string_literal: true

# Sections of small labelled values for the survey forms that are mostly fields rather than tables, laid out as on the
# system overview: a muted label over its value, in a grid six cells wide. A cell is [label, value] or [label, value,
# span] for one that takes several cells' width. A cell with no label (nil) is just its value, and a row of such cells
# sits close under the row or heading above it, with no room for labels. The grid is six cells wide across the page and four in a column. Cells with no value are left out, and a section with none at all is
# left out with its heading; so are cells whose value is the blank mark for something the record does not hold. A long value wraps, to a few lines at the most.
#
# Included with SurveyFormLayout, which supplies the heading, the colours and the page's measurements.
module SurveyFormCells
  WIDE_GRID_COLUMNS = 6
  NARROW_GRID_COLUMNS = 4
  # A frame at least this wide, in millimetres, has the wide grid.
  WIDE_FRAME = 150.0
  CELL_GAP = 3.0
  CELL_LABEL_SIZE = 1.8
  CELL_VALUE_SIZE = 2.5
  CELL_LINE_HEIGHT_RATIO = 1.45
  CELL_VALUE_OFFSET = 3.4
  CELL_ROW_GAP = 1.0
  CELLS_SECTION_GAP = 2.5
  MAX_VALUE_LINES = 3
  ELLIPSIS = '…'

  private

  # A heading and its cells. Returns the y below them, or y itself if there is nothing to show.
  def compose_section(y, title, cells)
    cells = cells.select { |_, value, _| value.present? && value != SurveyFormatting::BLANK }
    return y if cells.empty?

    compose_cells(compose_heading(y, title), cells) + CELLS_SECTION_GAP
  end

  def compose_cells(y, cells)
    packed_rows(cells).each do |row|
      lines = row.map { |cell| cell[:lines].size }.max
      offset = row.any? { |cell| cell[:label].present? } ? CELL_VALUE_OFFSET : 0.0
      row.each { |cell| draw_cell(cell, y, offset) }
      y += offset + (lines * cell_line_height) + CELL_ROW_GAP
    end
    y
  end

  def cell_line_height = CELL_VALUE_SIZE * CELL_LINE_HEIGHT_RATIO

  def grid_columns = frame_width >= WIDE_FRAME ? WIDE_GRID_COLUMNS : NARROW_GRID_COLUMNS

  def cell_unit = (frame_width - (CELL_GAP * (grid_columns - 1))) / grid_columns

  # The cells in rows of the grid's width, each with its left edge, width and wrapped value.
  def packed_rows(cells)
    rows = [[]]
    used = 0
    cells.each do |label, value, span|
      span = (span || 1).clamp(1, grid_columns)
      if used + span > grid_columns
        rows << []
        used = 0
      end
      width = (cell_unit * span) + (CELL_GAP * (span - 1))
      rows.last << { label: label, x: left + (used * (cell_unit + CELL_GAP)), width: width,
                     lines: wrap_value(value.to_s, width) }
      used += span
    end
    rows
  end

  def draw_cell(cell, top, offset)
    if cell[:label].present?
      @items << text(cell[:x], top + CELL_LABEL_SIZE, cell[:label].upcase, size: CELL_LABEL_SIZE, fill: :muted,
                                                                           spacing: 0.15)
    end
    cell[:lines].each_with_index do |line, index|
      @items << text(cell[:x], top + offset + CELL_VALUE_SIZE + (index * cell_line_height), line,
                     size: CELL_VALUE_SIZE)
    end
  end

  # Words are kept whole where they can be; the last line ends in an ellipsis if there is more than fits.
  def wrap_value(value, width)
    columns = [(width / (CELL_VALUE_SIZE * SvgMarkdownLayout::CHAR_RATIO)).floor, 1].max
    lines = []
    value.split.each do |word|
      word = "#{word[0, columns - 1]}#{ELLIPSIS}" if word.length > columns
      if lines.last && (lines.last.length + 1 + word.length) <= columns
        lines.last << " #{word}"
      else
        lines << word.dup
      end
    end
    return lines if lines.size <= MAX_VALUE_LINES

    kept = lines.first(MAX_VALUE_LINES)
    kept[-1] = "#{kept.last[0, columns - 1]}#{ELLIPSIS}"
    kept
  end
end
