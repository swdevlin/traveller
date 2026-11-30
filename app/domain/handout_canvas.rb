# frozen_string_literal: true

# Drawing primitives for the star system handout pages. Positions are millimetres. A Block is a
# group of primitives positioned relative to its own top left corner, so blocks can be built
# without knowing where on the page they will land, then translated into place.
class HandoutCanvas
  module Translatable
    def translate(dx, dy)
      moved = dup
      moved.x += dx
      moved.y += dy
      moved
    end
  end

  Text = Struct.new(:x, :y, :size, :text, :font, :fill, :weight, :italic, :strike, :underline, :anchor, :spacing,
                    keyword_init: true) do
    include Translatable
  end

  Rect = Struct.new(:x, :y, :width, :height, :fill, :stroke, :stroke_width, keyword_init: true) do
    include Translatable
  end

  # Degrees in a whole turn, for a Wedge.
  FULL_CIRCLE = 360.0

  # A slice of a pie chart: the sector of the circle of radius `radius` about (x, y) from `start` degrees clockwise
  # from the top, `sweep` degrees round. A sweep of the whole circle is the whole disc.
  Wedge = Struct.new(:x, :y, :radius, :start, :sweep, :fill, :stroke, :stroke_width, keyword_init: true) do
    include Translatable

    def full_circle? = sweep >= FULL_CIRCLE

    # The SVG path data, rounded to `places`, for a wedge that is not the whole disc.
    def path_data(places = 3)
      from = point(start, places)
      to = point(start + sweep, places)
      large_arc = sweep > (FULL_CIRCLE / 2) ? 1 : 0
      r = radius.round(places)
      "M#{x.round(places)} #{y.round(places)} L#{from.join(' ')} A#{r} #{r} 0 #{large_arc} 1 #{to.join(' ')} Z"
    end

    private

    def point(degrees, places)
      radians = (degrees - 90) * Math::PI / 180
      [(x + (radius * Math.cos(radians))).round(places), (y + (radius * Math.sin(radians))).round(places)]
    end
  end

  # A line through `points`, [[x, y], ...], unfilled: a leader from a label to what it names.
  Polyline = Struct.new(:points, :stroke, :stroke_width, keyword_init: true) do
    def translate(dx, dy)
      moved = dup
      moved.points = points.map { |x, y| [x + dx, y + dy] }
      moved
    end
  end

  Image = Struct.new(:x, :y, :width, :height, :href, keyword_init: true) do
    include Translatable
  end

  # The system subway map, drawn by the view from its StarSystemMapLayout. view_box is the part of
  # the layout's own coordinate space to show: [x, y, width, height].
  Subway = Struct.new(:x, :y, :width, :height, :layout, :view_box, keyword_init: true) do
    include Translatable
  end

  Block = Struct.new(:items, :height) do
    def self.empty = new([], 0)

    def translated(dx, dy)
      items.map { |item| item.translate(dx, dy) }
    end
  end
end
