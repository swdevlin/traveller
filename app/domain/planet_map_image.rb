# frozen_string_literal: true

require 'base64'

# A body's surface map as a data URI for the printed PDFs. The map is converted to PNG at a sensible size: it keeps
# the PDF small and does not depend on librsvg being able to read WebP.
module PlanetMapImage
  MAX_PIXELS = 1800

  # @return [Array(String, Float), nil] the data URI and the image's aspect ratio (width over height), or nil if the
  #   body has no map or it cannot be read
  def self.for(body)
    map = body.try(:planet_map)
    return unless map&.webp&.attached?

    image = Vips::Image.new_from_buffer(map.webp_data, '')
    image = image.thumbnail_image(MAX_PIXELS, size: :down) if image.width > MAX_PIXELS
    ["data:image/png;base64,#{Base64.strict_encode64(image.pngsave_buffer)}", image.width.to_f / image.height]
  rescue Vips::Error => e
    Rails.logger.warn("Printed map for #{body.id} could not be read: #{e.message}")
    nil
  end
end
