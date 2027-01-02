# frozen_string_literal: true

require 'base64'

# Turns an orbit map's SVG (MoonOrbitMap or StarOrbitMap, drawn for white paper) into a PNG data URI for the printed
# PDFs, at a sensible size, which keeps the PDF small. See MoonOrbitImage and StarOrbitImage.
module PrintedOrbitImage
  MAX_PIXELS = 1400
  # A map with many bodies is thousands of pixels across, which takes many seconds to draw and trim at full size. It is
  # drawn no larger than this, which leaves detail to spare once it is trimmed.
  MAX_DRAWN_PIXELS = MAX_PIXELS * 2
  THEME = 'light'
  # Pixels of paper kept around the drawing when it is trimmed, so the outermost labels don't touch the edge.
  TRIM_PADDING = 12
  # How far a pixel may differ from the white paper before it counts as part of the drawing.
  TRIM_THRESHOLD = 10

  # @return [Array(String, Float)] the data URI and the image's aspect ratio (width over height)
  def self.from_svg(svg, trim: false)
    image = Vips::Image.new_from_buffer(SvgRasteriser.new(svg, max_pixels: MAX_DRAWN_PIXELS).png, '')
    image = trimmed(image) if trim
    image = image.thumbnail_image(MAX_PIXELS, height: MAX_PIXELS, size: :down) if [image.width, image.height].max > MAX_PIXELS
    ["data:image/png;base64,#{Base64.strict_encode64(image.pngsave_buffer)}", image.width.to_f / image.height]
  end

  # An orbit map's square canvas reaches the farthest orbit in every direction, so eccentric orbits leave whole sides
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
