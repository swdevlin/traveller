# frozen_string_literal: true

require 'open3'
require 'tmpdir'

# Converts our own SVG output to a PDF with the rsvg-convert CLI. The page size is taken from the
# SVG's width and height, so give it millimetre units for print.
class SvgPdf
  def self.render(svg)
    data, status = Open3.capture2('rsvg-convert', '-f', 'pdf', stdin_data: svg, binmode: true)
    raise "rsvg-convert failed (exit #{status.exitstatus})" unless status.success?

    data
  end

  # One PDF with a page for each SVG, in order. rsvg-convert reads multiple files from disk, not from stdin.
  def self.render_pages(svgs)
    return render(svgs.first) if svgs.one?

    Dir.mktmpdir('svg-pdf') do |dir|
      paths = svgs.each_with_index.map do |svg, index|
        File.join(dir, format('page-%03d.svg', index)).tap { |path| File.write(path, svg) }
      end
      data, status = Open3.capture2('rsvg-convert', '-f', 'pdf', *paths, binmode: true)
      raise "rsvg-convert failed (exit #{status.exitstatus})" unless status.success?

      data
    end
  end
end
