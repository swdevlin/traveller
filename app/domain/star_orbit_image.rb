# frozen_string_literal: true

# A star's orbit map (StarOrbitMap) as a data URI for the printed PDFs, drawn for the page's white paper and trimmed to
# what is drawn (see PrintedOrbitImage).
module StarOrbitImage
  # @return [Array(String, Float), nil] the data URI and the image's aspect ratio (width over height), or nil if
  #   nothing orbits the star or the map cannot be drawn
  def self.for(star, show_distances: true, label_fill: nil, label_size: StarOrbitMap::BODY_LABEL_PX)
    map = StarOrbitMap.new(star, theme: PrintedOrbitImage::THEME, inline_images: true, show_distances: show_distances,
                                 label_fill: label_fill, label_size: label_size)
    return if map.placements.empty?

    PrintedOrbitImage.from_svg(map.to_svg, trim: true)
  rescue Vips::Error, RuntimeError => e
    Rails.logger.warn("Star orbit map for #{star.id} could not be drawn: #{e.message}")
    nil
  end
end
