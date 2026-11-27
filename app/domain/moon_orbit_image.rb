# frozen_string_literal: true

require 'base64'

# A planet's moon orbit map (MoonOrbitMap) as a data URI for the printed PDFs, drawn for the page's white paper. By
# default only the significant moons and the rings are shown, as on the planet's page when it is filtered. The map is converted to
# PNG at a sensible size, which keeps the PDF small.
module MoonOrbitImage
  MAX_PIXELS = 1400
  THEME = 'light'

  # @return [Array(String, Float), nil] the data URI and the image's aspect ratio (width over height), or nil if the
  #   body has no significant moons or the map cannot be drawn
  def self.for(body, significant_only: true, label: true)
    return unless body.moons_and_rings(significant_only: significant_only).exists?

    svg = MoonOrbitMap.new(body, significant_only: significant_only, theme: THEME, inline_images: true,
                           show_label: label).to_svg
    image = Vips::Image.new_from_buffer(SvgRasteriser.new(svg).png, '')
    image = image.thumbnail_image(MAX_PIXELS, size: :down) if image.width > MAX_PIXELS
    ["data:image/png;base64,#{Base64.strict_encode64(image.pngsave_buffer)}", image.width.to_f / image.height]
  rescue Vips::Error, RuntimeError => e
    Rails.logger.warn("Moon orbit map for #{body.id} could not be drawn: #{e.message}")
    nil
  end
end
