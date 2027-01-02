# frozen_string_literal: true

require 'base64'
require 'nokogiri'
require 'open3'

# Rasterises our own SVG output. ActiveStorage globally disables libvips's "untrusted"
# loaders (including svgload) at boot via Vips.block_untrusted(true), so the SVG goes
# through the rsvg-convert CLI to PNG first; PNG loading isn't blocked, so libvips can
# still encode the result.
#
# librsvg re-renders a <pattern> tile for every shape that uses it. Our maps fill ~2,500
# hexes with a feTurbulence texture pattern, which took ~28s. Each pattern is therefore
# rendered to a PNG once and swapped in as an <image>, giving byte-identical output in ~1s.
class SvgRasteriser
  def self.webp(svg)
    new(svg).webp
  end

  # Swaps references to the bundled /stellar_objects/*.webp images for inline data URIs, so
  # the SVG renders without fetching them: needed to rasterise it, or to serve it standalone.
  #
  # With +max_pixels+ the images are shrunk to fit that many pixels and embedded as PNG instead.
  # PDF output stores every embedded image at full size, so print output should not use the
  # bundled textures as they are.
  def self.embed_images(svg, max_pixels: nil)
    svg.gsub(%r{href="(/stellar_objects/[^"]+\.webp)"}) do
      path = Rails.root.join('public', Regexp.last_match(1).delete_prefix('/'))
      next Regexp.last_match(0) unless File.exist?(path)

      if max_pixels
        "href=\"data:image/png;base64,#{Base64.strict_encode64(downscaled_png(path, max_pixels))}\""
      else
        "href=\"data:image/webp;base64,#{Base64.strict_encode64(File.binread(path))}\""
      end
    end
  end

  def self.downscaled_png(path, max_pixels)
    @downscaled ||= {}
    @downscaled[[path.to_s, max_pixels]] ||=
      Vips::Image.new_from_file(path.to_s).thumbnail_image(max_pixels, size: :down).pngsave_buffer
  end

  # With +max_pixels+ a larger drawing is rendered to fit that many pixels a side, rather than at its full size.
  def initialize(svg, max_pixels: nil)
    @svg = svg
    @max_pixels = max_pixels
  end

  def webp
    Vips::Image.new_from_buffer(png, '').webpsave_buffer
  end

  def png
    render_png(bake_patterns(@svg), *size_limit)
  end

  private

  SVG_NS = { 's' => 'http://www.w3.org/2000/svg' }.freeze

  def size_limit
    return [] unless @max_pixels

    root = Nokogiri::XML(@svg).root
    return [] if [root['width'].to_f, root['height'].to_f].max <= @max_pixels

    ['--width', @max_pixels.to_s, '--height', @max_pixels.to_s, '--keep-aspect-ratio']
  end

  def render_png(svg, *options)
    data, status = Open3.capture2('rsvg-convert', '-f', 'png', *options, stdin_data: svg, binmode: true)
    raise "rsvg-convert failed (exit #{status.exitstatus})" unless status.success?

    data
  end

  def bake_patterns(svg)
    doc = Nokogiri::XML(svg)
    patterns = doc.xpath('//s:pattern[.//*[@filter]]', SVG_NS)
    return svg if patterns.empty?

    filters = doc.xpath('//s:filter', SVG_NS).map(&:to_xml).join
    patterns.each { |pattern| bake_pattern(doc, pattern, filters) }
    doc.to_xml
  end

  def bake_pattern(doc, pattern, filters)
    width = pattern['width']
    height = pattern['height']
    tile = %(<svg xmlns="http://www.w3.org/2000/svg" width="#{width}" height="#{height}">) +
           "<defs>#{filters}</defs>#{pattern.children.map(&:to_xml).join}</svg>"

    image = Nokogiri::XML::Node.new('image', doc)
    image['width'] = width
    image['height'] = height
    image['href'] = "data:image/png;base64,#{Base64.strict_encode64(render_png(tile))}"
    pattern.children.each(&:remove)
    pattern.add_child(image)
  end
end
