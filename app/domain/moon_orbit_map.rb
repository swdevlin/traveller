# frozen_string_literal: true

require 'erb'

# Draws the orbit map for a planet's moons as a standalone SVG: the planet at the centre, with
# its moons on concentric rings and its rings as translucent bands.
#
# Like StarOrbitMap the layout is rank-based rather than to scale: moons are spaced evenly
# outwards in order of distance, as a gas giant's outer moons can lie hundreds of planetary
# diameters out. Moon bearings are not recorded, so moons are fanned out by golden angle.
# The map is drawn large enough to show each moon in detail, so the canvas grows with the number
# of moons rather than the moons shrinking to fit. A ring's inner and outer edges are placed by interpolating between the moons either side.
class MoonOrbitMap
  include MoonMapAppearance
  include OrbitEllipse

  # Bump when the drawing changes, to invalidate cached output.
  VERSION = 10

  PLANET_RADIUS = 36
  ORBIT_MIN_MOON_RADIUS = 10
  ORBIT_MAX_MOON_RADIUS = 26
  # Least gap kept between the planet's edge and the closest point of a drawn orbit.
  PERIAPSIS_CLEARANCE_PX = 8
  INNER_PX = PLANET_RADIUS + 44
  # Room for the largest moon plus its labels beyond the outermost ring.
  EDGE_MARGIN = ORBIT_MAX_MOON_RADIUS + 36
  # Rough width of a character in the planet's name, to size the canvas to it when there are few moons.
  PLANET_LABEL_CHAR_PX = 10
  # With no distance text under the moons, only the name above needs room beyond the largest moon.
  COMPACT_EDGE_MARGIN = ORBIT_MAX_MOON_RADIUS + 26
  # Large enough that neighbouring rings clear the largest moon and its labels.
  RING_SPACING_PX = 72
  MOON_LABEL_PX = 13
  GOLDEN_ANGLE = 2.399963

  Placement = Struct.new(:body, :x, :y, :pixel_r, :ellipse)

  attr_reader :size, :placements

  # link_builder: callable taking a moon and returning its URL, or nil for no link.
  # inline_images: embed the object images as data URIs, for an SVG served or rasterised on its own.
  def initialize(planet, significant_only: false, theme: OrbitMapTheme::DEFAULT, link_builder: nil, inline_images: false,
                 show_label: true, show_distances: true, label_fill: nil, label_size: MOON_LABEL_PX)
    @planet = planet
    @show_distances = show_distances
    @label_fill = label_fill
    @label_size = label_size
    @show_label = show_label
    @palette = OrbitMapTheme.palette(theme)
    @link_builder = link_builder
    @inline_images = inline_images

    bodies = map_bodies(planet, significant_only)
    @rings, @moons = bodies.partition { |body| ring?(body) }

    # The outermost ring sits one margin in from the edge, so the canvas fits the rings snugly.
    @step = RING_SPACING_PX
    @edge_margin = show_distances ? EDGE_MARGIN : COMPACT_EDGE_MARGIN
    rings_half = INNER_PX + (@step * [@moons.size - 1, 0].max) + @edge_margin
    label_half = ((@show_label ? @planet.display_name.to_s.length : 0) * PLANET_LABEL_CHAR_PX / 2.0) + 8
    @center = 0
    @placements = @moons.each_with_index.map { |moon, i| place(moon, i) }
    # An eccentric orbit swings out past its ring, so the canvas has to hold the widest apoapsis.
    reach_half = @placements.map { |p| p.ellipse[:reach] + @edge_margin }.max.to_f
    @size = (2 * [rings_half, label_half, reach_half].max).ceil
    @center = @size / 2.0
    @placements = @placements.map { |p| shift(p) }
  end

  def to_svg
    parts = [svg_open, defs, style]
    parts << %(<rect width="#{@size}" height="#{@size}" fill="#{@palette.panel}"/>)
    parts.concat(@rings.map { |ring| ring_band(ring) })
    parts.concat(@placements.map { |placement| orbit_ring(placement) })
    parts << planet_svg
    parts.concat(@placements.map { |placement| moon_svg(placement) })
    parts << '</svg>'

    svg = parts.join("\n")
    @inline_images ? SvgRasteriser.embed_images(svg) : svg
  end

  private

  # Positions are worked out about the origin and shifted onto the canvas once its size is known.
  def place(moon, index)
    pixel_r = INNER_PX + (@step * index)
    position = moon.relative_orbit_position
    theta = position ? Math.atan2(position[1], position[0]) : fallback_bearing(moon)
    semi_major_km = [moon.distance_km.to_f, 1.0].max
    ellipse = ranked_orbit_ellipse(theta, current_km(position, semi_major_km), semi_major_km,
                                   drawn_eccentricity(moon, pixel_r), pixel_r,
                                   stored_direction: moon.longitude_of_periapsis_radians || fallback_periapsis(moon, theta, position))
    Placement.new(moon, ellipse[:r_px] * Math.cos(theta), ellipse[:r_px] * Math.sin(theta), pixel_r, ellipse)
  end

  # Moons with no recorded position are fanned out by golden angle on their id, so a moon keeps the same bearing
  # whichever moons are listed alongside it.
  def fallback_bearing(moon)
    (moon.id * GOLDEN_ANGLE) % (2 * Math::PI)
  end

  # With no position the moon is taken to be at its semi-major distance, which fixes where periapsis lies from
  # the real eccentricity (not the drawn one, which varies with the ring), so the orientation is the same in every view.
  def fallback_periapsis(moon, theta, position)
    return nil if position

    theta - Math.acos(-moon.eccentricity.to_f.clamp(0, 0.95))
  end

  # The rings are schematic, so a very eccentric orbit is flattened just enough that its periapsis clears the planet
  # rather than the drawn line cutting through it.
  def drawn_eccentricity(moon, pixel_r)
    [moon.eccentricity.to_f, 1 - ((PLANET_RADIUS + PERIAPSIS_CLEARANCE_PX) / pixel_r.to_f)].min
  end

  def shift(placement)
    Placement.new(placement.body, @center + placement.x, @center + placement.y, placement.pixel_r, placement.ellipse)
  end

  # The moon's current distance from the planet in km, from its real position when known and
  # otherwise its semi-major axis. Moons are worked in km from `orbit` (planetary diameters)
  # because the generator's `au` for a moon is not a usable distance from its planet.
  def current_km(position, semi_major_km)
    return semi_major_km unless position

    [Math.hypot(*position), 1.0].max
  end

  # Pixel radius for a distance in planetary diameters, interpolated between the moons' rings.
  # The planet's surface (half a diameter) anchors the inside, and distances past the last moon
  # continue at the last gap's rate.
  def pixel_for(distance)
    anchors = [[0.5, PLANET_RADIUS + 4.0]] + @placements.map { |p| [p.body.orbit.to_f, p.pixel_r] }
    anchors = anchors.uniq(&:first).sort_by(&:first)
    return anchors.first.last if anchors.size < 2

    lower, upper = anchors.each_cons(2).find { |_, b| distance <= b.first } || anchors.last(2)
    run = upper.first - lower.first
    fraction = run.zero? ? 0 : (distance - lower.first) / run
    lower.last + (fraction * (upper.last - lower.last))
  end

  def ring_band(ring)
    inner = [pixel_for(ring.inner_edge), PLANET_RADIUS + 2].max
    outer = [pixel_for(ring.outer_edge), inner + 3].max
    mid = (inner + outer) / 2.0
    %(<circle cx="#{n(@center)}" cy="#{n(@center)}" r="#{n(mid)}" fill="none" stroke="#{@palette.fg_muted}" ) +
      %(stroke-width="#{n(outer - inner)}" opacity="0.3"><title>#{esc(body_label(ring))}</title></circle>)
  end

  def orbit_ring(placement)
    ellipse = placement.ellipse
    cx = @center + ellipse[:offset_x]
    cy = @center + ellipse[:offset_y]
    %(<ellipse cx="#{n(cx)}" cy="#{n(cy)}" rx="#{n(ellipse[:rx])}" ry="#{n(ellipse[:ry])}" ) +
      %(transform="rotate(#{n(ellipse[:rotation_deg])} #{n(cx)} #{n(cy)})" fill="none" ) +
      %(stroke="#{@palette.fg_muted}" stroke-width="1.5" stroke-dasharray="2 3" opacity="0.9"/>)
  end

  def planet_svg
    image = planet_image(@planet)
    icon = if image
      %(<image href="/stellar_objects/#{image}.webp" x="#{n(@center - PLANET_RADIUS)}" y="#{n(@center - PLANET_RADIUS)}" ) +
        %(width="#{PLANET_RADIUS * 2}" height="#{PLANET_RADIUS * 2}" clip-path="url(#circle-clip)" preserveAspectRatio="xMidYMid slice"/>)
    else
      %(<circle cx="#{n(@center)}" cy="#{n(@center)}" r="#{PLANET_RADIUS}" fill="#{planet_fill(@planet)}" ) +
        %(stroke="#{@palette.outline}" stroke-width="1.5"/>)
    end
    label = @show_label ? %(<text x="#{n(@center)}" y="#{n(@center - PLANET_RADIUS - 8)}" text-anchor="middle" class="mm-planet-label">) +
            %(#{esc(@planet.display_name)}</text>) : ''
    "<g>#{icon}#{label}</g>"
  end

  def moon_svg(placement)
    moon = placement.body
    radius = orbit_moon_radius(moon)
    x = n(placement.x)
    y = n(placement.y)
    image = moon_image(moon)
    icon = if image
      %(<image href="/stellar_objects/#{image}.webp" x="#{n(placement.x - radius)}" y="#{n(placement.y - radius)}" ) +
        %(width="#{n(radius * 2)}" height="#{n(radius * 2)}" clip-path="url(#circle-clip)" preserveAspectRatio="xMidYMid slice"/>)
    else
      %(<circle cx="#{x}" cy="#{y}" r="#{n(radius)}" fill="#{moon_fill(moon)}" stroke="#{@palette.outline}" stroke-width="1.5"/>)
    end
    content = icon +
              %(<text x="#{x}" y="#{n(placement.y - radius - 6)}" text-anchor="middle" class="mm-label">#{esc(body_label(moon))}</text>)
    content += %(<text x="#{x}" y="#{n(placement.y + radius + 16)}" text-anchor="middle" class="mm-orbit">#{esc(format_distance(moon))}</text>) if @show_distances

    url = @link_builder&.call(moon)
    url ? %(<a href="#{esc(url)}" target="_top" class="mm-node">#{content}</a>) : "<g>#{content}</g>"
  end

  def orbit_moon_radius(moon)
    moon_radius(moon, min: ORBIT_MIN_MOON_RADIUS, max: ORBIT_MAX_MOON_RADIUS)
  end

  def svg_open
    %(<svg xmlns="http://www.w3.org/2000/svg" width="#{@size}" height="#{@size}" viewBox="0 0 #{@size} #{@size}" ) +
      %(style="max-width:100%;height:auto;display:block">)
  end

  def defs
    '<defs><clipPath id="circle-clip" clipPathUnits="objectBoundingBox"><circle cx="0.5" cy="0.5" r="0.5"/></clipPath></defs>'
  end

  def style
    <<~SVG.chomp
      <style>
        .mm-planet-label { font-family: "Tomorrow", system-ui, sans-serif; font-size: 15px; fill: #{@palette.highlight}; font-weight: 600; letter-spacing: 0.04em; }
        .mm-label { font-family: ui-monospace, monospace; font-size: #{@label_size}px; fill: #{@label_fill || @palette.highlight}; }
        .mm-orbit { font-family: ui-monospace, monospace; font-size: 12px; fill: #{@palette.fg_muted}; }
        .mm-node { cursor: pointer; }
        .mm-node:hover circle, .mm-node:hover image { opacity: 0.75; }
        a { text-decoration: none; }
      </style>
    SVG
  end

  def n(value)
    value.round(2)
  end

  def esc(text)
    ERB::Util.html_escape(text)
  end
end
