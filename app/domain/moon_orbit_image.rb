# frozen_string_literal: true

require 'base64'

# A planet's moon orbit map (MoonOrbitMap) as a data URI for the printed PDFs, drawn for the page's white paper. By
# default only the significant moons and the rings are shown, as on the planet's page when it is filtered. The map is converted to
# PNG at a sensible size, which keeps the PDF small.
module MoonOrbitImage
  MAX_PIXELS = 1400
  THEME = 'light'
  # Pixels of paper kept around the drawing when it is trimmed, so the outermost labels don't touch the edge.
  TRIM_PADDING = 12
  # How far a pixel may differ from the white paper before it counts as part of the drawing.
  TRIM_THRESHOLD = 10

  # @return [Array(String, Float), nil] the data URI and the image's aspect ratio (width over height), or nil if the
  #   body has no significant moons or the map cannot be drawn
  def self.for(body, significant_only: true, label: true, show_distances: true, label_fill: nil, label_size: MoonOrbitMap::MOON_LABEL_PX,
               trim: false)
    return unless body.moons_and_rings(significant_only: significant_only).exists?

    svg = MoonOrbitMap.new(body, significant_only: significant_only, theme: THEME, inline_images: true,
                           show_label: label, show_distances: show_distances, label_fill: label_fill, label_size: label_size).to_svg
    image = Vips::Image.new_from_buffer(SvgRasteriser.new(svg).png, '')
    image = trimmed(image) if trim
    image = image.thumbnail_image(MAX_PIXELS, height: MAX_PIXELS, size: :down) if [image.width, image.height].max > MAX_PIXELS
    ["data:image/png;base64,#{Base64.strict_encode64(image.pngsave_buffer)}", image.width.to_f / image.height]
  rescue Vips::Error, RuntimeError => e
    Rails.logger.warn("Moon orbit map for #{body.id} could not be drawn: #{e.message}")
    nil
  end

  # The map's square canvas reaches the farthest orbit in every direction, so eccentric orbits leave whole sides
  # empty. This crops to what is drawn, plus a little padding.
  def self.trimmed(image)
    left, top, width, height = image.flatten(background: 255)
                                    .find_trim(threshold: TRIM_THRESHOLD, background: 255)
    return image if width.zero? || height.zero?

    left = [left - TRIM_PADDING, 0].max
    top = [top - TRIM_PADDING, 0].max
    width = [width + (2 * TRIM_PADDING), image.width - left].min
    height = [height + (2 * TRIM_PADDING), image.height - top].min
    image.crop(left, top, width, height)
  end
  private_class_method :trimmed
end
