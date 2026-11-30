# frozen_string_literal: true

# A schematic map of a system, or of the objects orbiting a star, as a strip across the top of a survey form: the same
# map as on the system overview (see StarSystemMapLayout), drawn by star_systems/handout.svg.erb.
#
# The map takes the room the tables below it leave, though never less than SCHEMATIC_SHARE of what is left under the
# headline figures, so that a long list of objects, which can be made shorter, cannot squeeze it out.
#
# Included with SurveyFormLayout, which supplies the headings and the page's measurements.
module SurveyFormSchematic
  include SurveyFormLayout

  SCHEMATIC_SHARE = 0.27
  SCHEMATIC_MIN_HEIGHT = 16.0
  # However much room there is, a map with little in it is not made taller than this, in millimetres.
  SCHEMATIC_MAX_HEIGHT = 45.0
  # The room the layout leaves above and below the nodes for the labels drawn there, in the layout's own units.
  SCHEMATIC_LABEL_ABOVE = 32
  SCHEMATIC_LABEL_BELOW = 30

  private

  # Draws the map for the layout under a heading, and returns the y below it. `tables_height` is how much room the
  # tables that follow would like. With no title the map has no heading of its own, for a page whose heading covers it.
  def compose_schematic(top, layout, tables_height, title: 'Stellar system schematic')
    box = schematic_view_box(layout)
    y = top
    if title
      y = compose_heading(top, title)
      @items << text(@width - MARGIN, top + 2.4, 'NOT TO SCALE', size: 1.7, fill: :muted, anchor: 'end')
    end
    limit = [[schematic_room(bottom - top, tables_height), SCHEMATIC_MAX_HEIGHT].min, SCHEMATIC_MIN_HEIGHT].max
    strip_height = (content_width * box[3] / box[2]).clamp(SCHEMATIC_MIN_HEIGHT, limit)
    @items << HandoutCanvas::Subway.new(x: MARGIN, y: y, width: content_width, height: strip_height, layout: layout,
                                        view_box: box)
    y + strip_height + SECTION_GAP
  end

  def schematic_room(room, tables_height)
    room - [tables_height + HEADING_HEIGHT + SECTION_GAP, room * (1 - SCHEMATIC_SHARE)].min - SECTION_GAP
  end

  # The layout leaves a generous margin above and below the track; crop it to the content.
  def schematic_view_box(layout)
    return [0, 0, layout.svg_width, layout.svg_height] if layout.nodes.empty?

    top = [layout.nodes.map { |node| node.y - node.radius }.min - SCHEMATIC_LABEL_ABOVE, 0].max
    bottom = [layout.nodes.map { |node| node.y + node.radius }.max + SCHEMATIC_LABEL_BELOW, layout.svg_height].min
    [0, top, layout.svg_width, bottom - top]
  end
end
