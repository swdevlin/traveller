# frozen_string_literal: true

# A planet's moon orbit map (MoonOrbitMap) as a data URI for the printed PDFs, drawn for the page's white paper (see
# PrintedOrbitImage). By default only the significant moons and the rings are shown, as on the planet's page when it is
# filtered.
module MoonOrbitImage
  # @return [Array(String, Float), nil] the data URI and the image's aspect ratio (width over height), or nil if the
  #   body has no significant moons or the map cannot be drawn
  def self.for(body, significant_only: true, label: true, show_distances: true, label_fill: nil, label_size: MoonOrbitMap::MOON_LABEL_PX,
               trim: false)
    return unless body.moons_and_rings(significant_only: significant_only).exists?

    svg = MoonOrbitMap.new(body, significant_only: significant_only, theme: PrintedOrbitImage::THEME, inline_images: true,
                           show_label: label, show_distances: show_distances, label_fill: label_fill, label_size: label_size).to_svg
    PrintedOrbitImage.from_svg(svg, trim: trim)
  rescue Vips::Error, RuntimeError => e
    Rails.logger.warn("Moon orbit map for #{body.id} could not be drawn: #{e.message}")
    nil
  end
end
